#!/usr/bin/env bats
# basic/07-swap.sh: the size rule, create when missing, grow live, never shrink.

load helpers

eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export BLE_MEMINFO="$BATS_TEST_TMPDIR/meminfo"
    export BLE_PROC_SWAPS="$BATS_TEST_TMPDIR/swaps"
    export BLE_FSTAB="$BATS_TEST_TMPDIR/fstab"
    export BLE_SWAP_FILE="$BATS_TEST_TMPDIR/swap.img"
    printf 'Filename\tType\tSize\tUsed\tPriority\n' > "$BLE_PROC_SWAPS"
    echo 'UUID=x / ext4 defaults 0 1' > "$BLE_FSTAB"
    export FAKE_DF_KIB=$(( 200 * 1048576 ))          # 200 GB free
    fake_cmd df 'printf "Avail\n%s\n" "$FAKE_DF_KIB"'
    fake_cmd systemd-detect-virt 'exit 1'            # not a container
    for c in swapon swapoff mkswap chmod; do
        fake_cmd "$c" "echo \"$c \$*\" >> \"\$FAKE_LOG\""
    done
    fake_cmd fallocate 'echo "fallocate $*" >> "$FAKE_LOG"; touch "${!#}"'
    # sudo -n true must pass (can_sudo); the rest is logged by the fakes it runs.
    fake_cmd sudo '[[ "$1" == -n ]] && shift; "$@"'
}

ram_gb() { echo "MemTotal: $(( $1 * 1048576 - 300000 )) kB" > "$BLE_MEMINFO"; }
swap_line() { printf '%s\tfile\t%s\t%s\t-2\n' "$1" "$2" "$3" >> "$BLE_PROC_SWAPS"; }

@test "swap: target is RAM/2 rounded up to 2, 4, 6 or 8 GB" {
    local ram want
    for pair in 1:2 2:2 4:2 6:4 8:4 10:6 12:6 14:8 15:8 16:8 32:8 64:8; do
        ram="${pair%:*}" want="${pair#*:}"
        run bash -c "source <(sed -n '/^swap_target_mib()/,/^}/p; /^MIN_GIB=/p; /^MAX_GIB=/p' '$REPO/basic/07-swap.sh'); swap_target_mib $(( ram * 1048576 - 300000 ))"
        [ "$output" -eq $(( want * 1024 )) ] || { echo "RAM $ram GB: got $output"; false; }
    done
}

@test "swap: no swap at all creates the file, turns it on, adds it to fstab" {
    ram_gb 16
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    grep -qx "fallocate -l 8192M $BLE_SWAP_FILE" "$FAKE_LOG"
    grep -qx "swapon $BLE_SWAP_FILE" "$FAKE_LOG"
    grep -q "^$BLE_SWAP_FILE[[:space:]]none[[:space:]]swap" "$BLE_FSTAB"
}

@test "swap: big enough is left alone" {
    ram_gb 16
    swap_line "$BLE_SWAP_FILE" 8388604 0
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
    [[ "$output" == *"fine"* ]]
}

@test "swap: bigger than the target is never shrunk" {
    ram_gb 8
    swap_line "$BLE_SWAP_FILE" $(( 16 * 1048576 )) 0
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "swap: too small grows live — temp swap on before the old one goes off" {
    ram_gb 16
    swap_line "$BLE_SWAP_FILE" 4194300 300000
    touch "$BLE_SWAP_FILE"
    printf '%s\tnone\tswap\tsw\t0\t0\n' "$BLE_SWAP_FILE" >> "$BLE_FSTAB"
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    local tmp="$BLE_SWAP_FILE.ble-tmp"
    # The order is the whole point: tmp on, old off, new on, tmp off.
    grep -E '^swap(on|off) ' "$FAKE_LOG" > "$BATS_TEST_TMPDIR/order"
    diff <(printf '%s\n' "swapon $tmp" "swapoff $BLE_SWAP_FILE" "swapon $BLE_SWAP_FILE" "swapoff $tmp") \
        "$BATS_TEST_TMPDIR/order"
    grep -qx "fallocate -l 8192M $BLE_SWAP_FILE" "$FAKE_LOG"
    [ ! -e "$tmp" ]
    [ "$(grep -c "^$BLE_SWAP_FILE[[:space:]]" "$BLE_FSTAB")" -eq 1 ]
}

@test "swap: an old file under another name is replaced and leaves fstab" {
    ram_gb 8
    local old="$BATS_TEST_TMPDIR/swapfile"
    swap_line "$old" 1048572 0
    touch "$old"
    printf '%s none swap sw 0 0\n' "$old" >> "$BLE_FSTAB"
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    [ ! -e "$old" ]
    ! grep -q "^$old " "$BLE_FSTAB"
    grep -q "^$BLE_SWAP_FILE[[:space:]]" "$BLE_FSTAB"
}

@test "swap: if the old swap cannot go off, it stays and the temp swap is removed" {
    ram_gb 16
    swap_line "$BLE_SWAP_FILE" 4194300 0
    touch "$BLE_SWAP_FILE"
    fake_cmd swapoff 'echo "swapoff $*" >> "$FAKE_LOG"; [[ "$1" == *ble-tmp ]]'
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    [ -e "$BLE_SWAP_FILE" ]
    ! grep -q "fallocate -l 8192M" "$FAKE_LOG"
    [ ! -e "$BLE_SWAP_FILE.ble-tmp" ]
    [[ "$output" == *"partly"* ]]
}

@test "swap: a swap partition is only warned about" {
    ram_gb 16
    printf '/dev/sda2\tpartition\t1048572\t0\t-2\n' >> "$BLE_PROC_SWAPS"
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
    [[ "$output" == *"partition"* ]]
}

@test "swap: zram does not count as swap" {
    ram_gb 8
    printf '/dev/zram0\tpartition\t8388604\t0\t100\n' >> "$BLE_PROC_SWAPS"
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -qx "fallocate -l 4096M $BLE_SWAP_FILE" "$FAKE_LOG"
}

@test "swap: small disk caps the size to a standard one under a quarter of free space" {
    ram_gb 16
    export FAKE_DF_KIB=$(( 20 * 1048576 ))           # 20 GB free → at most 4 GB
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -qx "fallocate -l 4096M $BLE_SWAP_FILE" "$FAKE_LOG"
}

@test "swap: inside a container nothing happens" {
    ram_gb 16
    fake_cmd systemd-detect-virt 'exit 0'
    run bash "$REPO/basic/07-swap.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
    [[ "$output" == *"container"* ]]
}

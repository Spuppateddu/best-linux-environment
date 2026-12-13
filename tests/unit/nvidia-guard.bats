#!/usr/bin/env bats
# updates/ble-nvidia-guard, its apt hook, basic/28-nvidia-guard.sh that installs
# them, and the NVIDIA step of b-update. /boot, /lib/modules, grub.cfg and
# update-grub are all fakes under the test's own folder.

load helpers

eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export BLE_BOOT_DIR="$BATS_TEST_TMPDIR/boot"
    export BLE_MODULES_DIR="$BATS_TEST_TMPDIR/modules"
    export BLE_GRUB_D="$BATS_TEST_TMPDIR/grub.d"
    export BLE_GRUB_CFG="$BATS_TEST_TMPDIR/grub.cfg"
    export BLE_UPDATE_GRUB="$FAKE_BIN/update-grub"
    export BLE_APT_CONF_D="$BATS_TEST_TMPDIR/apt.conf.d"
    export BLE_NVIDIA_GUARD="$BATS_TEST_TMPDIR/sbin/ble-nvidia-guard"
    export DROPIN="$BLE_GRUB_D/99-ble-nvidia-guard.cfg"
    mkdir -p "$BLE_BOOT_DIR" "$BLE_MODULES_DIR"
    fake_cmd update-grub 'echo "update-grub" >> "$FAKE_LOG"'
    # dpkg-query -W -f=... 'linux-modules-nvidia-*-KERNEL': the installed module
    # packages listed in $FAKE_DPKG whose name ends in -KERNEL.
    fake_cmd dpkg-query 'pat="${!#}"; k="${pat##*-\*-}"
        awk -v k="$k" '\''$1 ~ ("^linux-modules-nvidia-.*-" k "$") {print $2, $1}'\'' "$FAKE_DPKG"'
    GUARD="$REPO/updates/ble-nvidia-guard"
}

# kernel VERSION [nvidia]  — an installed kernel, with the NVIDIA module if asked;
# with it, also its module package and its GRUB entry.
kernel() {
    touch "$BLE_BOOT_DIR/vmlinuz-$1"
    mkdir -p "$BLE_MODULES_DIR/$1/kernel"
    if [[ "${2:-}" == nvidia ]]; then
        mkdir -p "$BLE_MODULES_DIR/$1/kernel/nvidia-595-open"
        touch "$BLE_MODULES_DIR/$1/kernel/nvidia-595-open/nvidia.ko"
        pkg_status "linux-modules-nvidia-595-open-$1" installed
    fi
}

# grub_cfg VERSION...  — a grub.cfg with these kernels under "Advanced options".
grub_cfg() {
    local u=1234-abcd v
    {
        echo "menuentry 'Ubuntu' --class ubuntu \$menuentry_id_option 'gnulinux-simple-$u' {"
        echo "}"
        echo "submenu 'Advanced options for Ubuntu' \$menuentry_id_option 'gnulinux-advanced-$u' {"
        for v in "$@"; do
            echo "  menuentry 'Ubuntu, with Linux $v' --class ubuntu \$menuentry_id_option 'gnulinux-$v-advanced-$u' {"
            echo "  }"
            echo "  menuentry 'Ubuntu, with Linux $v (recovery mode)' \$menuentry_id_option 'gnulinux-$v-recovery-$u' {"
            echo "  }"
        done
        echo "}"
    } > "$BLE_GRUB_CFG"
}

@test "guard: newest kernel has its module — no pin, no update-grub" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic nvidia
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    [ ! -e "$DROPIN" ]
    [ ! -s "$FAKE_LOG" ]
}

@test "guard: newest kernel lacks the module — GRUB boots the newest one that has it" {
    kernel 7.0.0-42-generic             # older, lost its module: must not be picked
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic 7.0.0-42-generic
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    grep -qx 'GRUB_DEFAULT="gnulinux-advanced-1234-abcd>gnulinux-7.0.0-44-generic-advanced-1234-abcd"' "$DROPIN"
    [ "$(grep -c update-grub "$FAKE_LOG")" -eq 1 ]
    [[ "$output" == *"7.0.0-48-generic has no NVIDIA module (linux-modules-nvidia-595-open-7.0.0-48-generic)"* ]]
    [[ "$output" == *"boot 7.0.0-44-generic"* ]]
}

@test "guard: a second run with the same pin does not run update-grub again" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic
    run bash "$GUARD"
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    [ "$(grep -c update-grub "$FAKE_LOG")" -eq 1 ]
}

@test "guard: the module arrives — pin removed, GRUB back to the newest" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic
    run bash "$GUARD"
    [ -e "$DROPIN" ]
    kernel 7.0.0-48-generic nvidia
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    [ ! -e "$DROPIN" ]
    [ "$(grep -c update-grub "$FAKE_LOG")" -eq 2 ]
}

@test "guard: no kernel has the module (no NVIDIA driver) — does nothing" {
    kernel 7.0.0-44-generic
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    [ ! -e "$DROPIN" ]
    [ ! -s "$FAKE_LOG" ]
}

@test "guard: no GRUB entry for the good kernel — warns, writes nothing, still exits 0" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic
    run bash "$GUARD"
    [ "$status" -eq 0 ]
    [ ! -e "$DROPIN" ]
    [[ "$output" == *"Do not reboot"* ]]
}

@test "guard: sorts kernel versions as versions, not as text" {
    kernel 7.0.0-9-generic
    kernel 7.0.0-10-generic nvidia
    grub_cfg 7.0.0-10-generic 7.0.0-9-generic
    run bash "$GUARD"
    [ ! -e "$DROPIN" ]
}

@test "guard --missing: the package only when the newest kernel lacks it" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    run bash "$GUARD" --missing
    [ "$output" = "linux-modules-nvidia-595-open-7.0.0-48-generic" ]
    kernel 7.0.0-48-generic nvidia
    run bash "$GUARD" --missing
    [ -z "$output" ]
}

@test "guard --unpin: removes the pin; an unknown option is refused" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    grub_cfg 7.0.0-48-generic 7.0.0-44-generic
    run bash "$GUARD"
    run bash "$GUARD" --unpin
    [ ! -e "$DROPIN" ]
    run bash "$GUARD" --nope
    [ "$status" -eq 2 ]
}

@test "apt hook: runs the guard after dpkg, and can never fail apt" {
    grep -q 'DPkg::Post-Invoke' "$REPO/updates/53ble-nvidia-guard"
    grep -q '/usr/local/sbin/ble-nvidia-guard || true' "$REPO/updates/53ble-nvidia-guard"
}

# ── basic/28-nvidia-guard.sh ──────────────────────────────────────────────────
# install with sudo is faked: it copies, without the owner flags.
fake_install() {
    fake_cmd install 'args=(); while [[ $# -gt 0 ]]; do case "$1" in -D) shift;; -m|-o|-g) shift 2;; *) args+=("$1"); shift;; esac; done
        mkdir -p "$(dirname "${args[1]}")"; cp "${args[0]}" "${args[1]}"'
}

@test "module: NVIDIA card — installs the guard and the apt hook, then runs it" {
    fake_cmd lspci 'echo "01:00.0 0300: 10de:2783 (rev a1)"'
    fake_install
    kernel 7.0.0-48-generic nvidia
    run bash "$REPO/basic/28-nvidia-guard.sh" </dev/null
    [ "$status" -eq 0 ]
    [ -x "$BLE_NVIDIA_GUARD" ] || [ -e "$BLE_NVIDIA_GUARD" ]
    cmp "$REPO/updates/53ble-nvidia-guard" "$BLE_APT_CONF_D/53ble-nvidia-guard"
    grep -qx "sudo $BLE_NVIDIA_GUARD" "$FAKE_LOG"
}

@test "module: no NVIDIA card — installs nothing" {
    fake_cmd lspci 'echo "10:00.0 0300: 1002:13c0 (rev c5)"'
    run bash "$REPO/basic/28-nvidia-guard.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -e "$BLE_NVIDIA_GUARD" ]
    [ ! -e "$BLE_APT_CONF_D/53ble-nvidia-guard" ]
}

@test "module: no NVIDIA card but an old hook — removes it" {
    fake_cmd lspci 'echo "10:00.0 0300: 1002:13c0 (rev c5)"'
    mkdir -p "$(dirname "$BLE_NVIDIA_GUARD")" "$BLE_APT_CONF_D"
    cp "$REPO/updates/ble-nvidia-guard" "$BLE_NVIDIA_GUARD"
    cp "$REPO/updates/53ble-nvidia-guard" "$BLE_APT_CONF_D/"
    run bash "$REPO/basic/28-nvidia-guard.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -e "$BLE_NVIDIA_GUARD" ]
    [ ! -e "$BLE_APT_CONF_D/53ble-nvidia-guard" ]
}

# ── b-update ──────────────────────────────────────────────────────────────────
b_update_nv() {
    fake_cmd apt 'echo "apt $*" >> "$FAKE_LOG"'
    # sudo -v (the password up front) only checks: log it, run nothing.
    fake_cmd sudo '[[ "$1" == -v ]] && { echo "sudo -v" >> "$FAKE_LOG"; exit 0; }
        [[ "$1" == -n ]] && shift; echo "sudo $*" >> "$FAKE_LOG"; "$@"'
    mkdir -p "$(dirname "$BLE_NVIDIA_GUARD")"
    cp "$REPO/updates/ble-nvidia-guard" "$BLE_NVIDIA_GUARD"
    chmod +x "$BLE_NVIDIA_GUARD"
    local tools="$BATS_TEST_TMPDIR/tools" t
    mkdir -p "$tools"
    for t in bash cat env grep mkdir mv sleep awk find sort cut dirname touch; do
        ln -sf "$(command -v "$t")" "$tools/$t"
    done
    run env PATH="$FAKE_BIN:$tools" BLE_REBOOT_REQUIRED=/nonexistent bash "$REPO/updates/b-update" "$@"
}

@test "b-update: installs the missing NVIDIA module by name when apt has it" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    b_update_nv
    [ "$status" -eq 0 ]
    grep -qx 'apt -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold install linux-modules-nvidia-595-open-7.0.0-48-generic' "$FAKE_LOG"
}

@test "b-update: module not out yet — says so, installs nothing, still succeeds" {
    kernel 7.0.0-44-generic nvidia
    kernel 7.0.0-48-generic
    fake_cmd apt-cache 'echo "  Candidate: (none)"'
    b_update_nv
    [ "$status" -eq 0 ]
    ! grep -q 'apt install' "$FAKE_LOG"
    [[ "$output" == *"is not out yet"* ]]
}

@test "b-update: nothing missing — no NVIDIA step" {
    kernel 7.0.0-48-generic nvidia
    b_update_nv
    [ "$status" -eq 0 ]
    [[ "$output" != *"NVIDIA module"* ]]
}

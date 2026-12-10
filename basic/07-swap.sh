#!/usr/bin/env bash
# Swap on disk: created when missing, grown when smaller than the target. Never
# shrunk. Target = RAM / 2 rounded UP to a standard size: 2, 4, 6 or 8 GB only.
# RAM is rounded up to a whole GB first (a "16 GB" PC shows 15.5). Not asked:
# every machine wants it. Runs from ./setup.sh (b-setup), never at boot.
#
# Grown live, with no reboot: a temporary swap file takes what is in use first,
# so switching off the old swap never has to squeeze it back into a full RAM.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

# Overridable for the unit tests only.
MEMINFO="${BLE_MEMINFO:-/proc/meminfo}"
PROC_SWAPS="${BLE_PROC_SWAPS:-/proc/swaps}"
FSTAB="${BLE_FSTAB:-/etc/fstab}"
SWAP_FILE="${BLE_SWAP_FILE:-/swap.img}"          # the name Ubuntu's installer uses
TMP_SWAP="${SWAP_FILE}.ble-tmp"

MIN_GIB=2
MAX_GIB=8

# swap_target_mib RAM_KIB  — the size we want, in MiB: 2048, 4096, 6144 or 8192.
swap_target_mib() {
    local ram_gib=$(( ($1 + 1048575) / 1048576 ))
    local half=$(( (ram_gib + 1) / 2 ))
    local gib=$(( (half + 1) / 2 * 2 ))
    (( gib < MIN_GIB )) && gib=$MIN_GIB
    (( gib > MAX_GIB )) && gib=$MAX_GIB
    printf '%s\n' $(( gib * 1024 ))
}

# quiet CMD...  — run, with stdout hidden; a dry run still shows the command.
quiet() {
    if [[ "$DRY_RUN" == true ]]; then run "$@"; else "$@" >/dev/null; fi
}

# make_swap_file PATH MIB  — a new swap file. btrfs needs its own tool: a plain
# fallocate'd file is refused there (copy-on-write).
make_swap_file() {
    local path="$1" mib="$2"
    if [[ "$(stat -f -c %T "$(dirname "$path")")" == btrfs ]]; then
        quiet sudo btrfs filesystem mkswapfile --size "${mib}m" "$path"
        return
    fi
    run sudo fallocate -l "${mib}M" "$path" \
        || run sudo dd if=/dev/zero of="$path" bs=1M count="$mib" status=none
    run sudo chmod 600 "$path"
    quiet sudo mkswap "$path"
}

# fstab_drop PATH  — remove PATH's swap line from fstab, if it has one.
fstab_drop() {
    awk -v p="$1" '$1 == p { found=1 } END { exit !found }' "$FSTAB" 2>/dev/null || return 0
    run sudo sed -i "\\|^[[:space:]]*$1[[:space:]]|d" "$FSTAB"
}

# fstab_add PATH  — add PATH's swap line, if missing, so it comes back at boot.
fstab_add() {
    awk -v p="$1" '$1 == p { found=1 } END { exit !found }' "$FSTAB" 2>/dev/null && return 0
    if [[ "$DRY_RUN" == true ]]; then
        run sudo tee -a "$FSTAB" "<<< $1 none swap sw 0 0"
    else
        printf '%s\tnone\tswap\tsw\t0\t0\n' "$1" | sudo tee -a "$FSTAB" >/dev/null
    fi
}

title "Swap"

# A container shares the host's kernel and memory: swapon is refused there.
if has_cmd systemd-detect-virt && systemd-detect-virt --container -q 2>/dev/null; then
    skip "Inside a container — swap belongs to the host, skipping."
    exit 0
fi

ram_kib="$(awk '/^MemTotal:/ { print $2 }' "$MEMINFO")"
target_mib="$(swap_target_mib "$ram_kib")"

# What is on now. zram is compressed RAM, not disk: it does not count.
disk_kib=0 used_kib=0 old_files=() partitions=()
while read -r name type size used _; do
    [[ "$name" == /dev/zram* ]] && continue
    disk_kib=$(( disk_kib + size )); used_kib=$(( used_kib + used ))
    if [[ "$type" == file ]]; then old_files+=("$name"); else partitions+=("$name"); fi
done < <(tail -n +2 "$PROC_SWAPS")
disk_mib=$(( disk_kib / 1024 ))
ram_gib=$(( (ram_kib + 1048575) / 1048576 ))

# Under 90% of the target: grow. Above it, rounding is not worth a resize.
if (( disk_mib * 10 >= target_mib * 9 )); then
    skip "Swap ${disk_mib} MiB, target ${target_mib} MiB for ${ram_gib} GB of RAM — fine."
    exit 0
fi
if (( ${#partitions[@]} > 0 )); then
    warn "Swap ${disk_mib} MiB is under the target ${target_mib} MiB, but it is a partition"
    warn "(${partitions[*]}): resizing partitions is not done automatically."
    exit 0
fi

# Never more than a quarter of the free disk. Space the old files hold comes back.
old_kib=0
for f in ${old_files[@]+"${old_files[@]}"}; do
    old_kib=$(( old_kib + $(awk -v p="$f" '$1 == p { print $3 }' "$PROC_SWAPS") ))
done
free_kib="$(df --output=avail -k "$(dirname "$SWAP_FILE")" | tail -n 1 | tr -d ' ')"
# Rounded down to a standard size too.
cap_mib=$(( (free_kib + old_kib) / 1048576 / 4 / 2 * 2 * 1024 ))
if (( target_mib > cap_mib )); then
    target_mib=$cap_mib
    if (( target_mib < MIN_GIB * 1024 || disk_mib * 10 >= target_mib * 9 )); then
        warn "Not enough free disk for a bigger swap (target cut to ${target_mib} MiB) — left as it is."
        exit 0
    fi
fi

if [[ "$DRY_RUN" != true ]] && ! can_sudo; then
    skip "No terminal to authenticate sudo — run ./setup.sh from a terminal to fix the swap."
    exit 0
fi

# ── no swap at all: just make it ─────────────────────────────────────────────
if (( ${#old_files[@]} == 0 )); then
    step "creating ${SWAP_FILE} (${target_mib} MiB) — this PC had no swap"
    make_swap_file "$SWAP_FILE" "$target_mib"
    run sudo swapon "$SWAP_FILE"
    fstab_add "$SWAP_FILE"
    ok "Swap ${target_mib} MiB on ${SWAP_FILE}, and in ${FSTAB} for the next boots."
    exit 0
fi

# ── grow: temporary swap first, then replace the old ones ───────────────────
tmp_mib=$(( used_kib / 1024 + 512 ))
(( tmp_mib < 1024 )) && tmp_mib=1024
if (( free_kib / 1024 < tmp_mib + 512 )); then
    warn "Not enough free disk for the temporary swap (${tmp_mib} MiB) — swap left as it is."
    exit 0
fi

step "growing swap: ${disk_mib} MiB → ${target_mib} MiB (${ram_gib} GB of RAM)"
make_swap_file "$TMP_SWAP" "$tmp_mib"
if ! run sudo swapon "$TMP_SWAP"; then
    run sudo rm -f "$TMP_SWAP"
    warn "Could not turn on the temporary swap — swap left as it is."
    exit 0
fi

failed=false
for f in "${old_files[@]}"; do
    if run sudo swapoff "$f"; then
        run sudo rm -f "$f"
        [[ "$f" == "$SWAP_FILE" ]] || fstab_drop "$f"   # same name: its line stays
    else
        warn "Could not switch off ${f} — it stays as it is."
        failed=true
    fi
done

if [[ "$failed" == false ]] || [[ ! -e "$SWAP_FILE" ]]; then
    make_swap_file "$SWAP_FILE" "$target_mib"
    run sudo swapon "$SWAP_FILE"
    fstab_add "$SWAP_FILE"
fi

# The temporary swap empties back into the new one.
if run sudo swapoff "$TMP_SWAP"; then
    run sudo rm -f "$TMP_SWAP"
else
    warn "Could not switch off ${TMP_SWAP}: it is gone at the next reboot; delete the file then."
fi

if [[ "$failed" == true ]]; then
    warn "Swap only partly changed — run ./setup.sh again."
else
    ok "Swap now ${target_mib} MiB on ${SWAP_FILE}, and in ${FSTAB} for the next boots."
fi

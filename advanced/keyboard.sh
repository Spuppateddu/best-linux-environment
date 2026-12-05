#!/usr/bin/env bash
# Per-keyboard key remaps, as udev hwdb files from keyboard/ (every *.hwdb there).
# Today: the HHKB Hybrid's Power, Sleep and Print Screen keys do nothing. Only
# that keyboard changes. Caps Lock -> Ctrl is not here: it is setxkbmap
# ctrl:nocaps in the i3 config, for every keyboard.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

HWDB_DIR=/etc/udev/hwdb.d
SRCS=("$BLE_ROOT"/keyboard/*.hwdb)
# Remaps this module used to install and no longer ships: removed on the next
# run, so a PC that had them goes back to what the keyboard sends.
STALE=("$HWDB_DIR/90-ble-epomaker-th66.hwdb")

# Rebuild the hwdb and re-read every keyboard, so the remap is live now:
# no reboot, no re-plug.
reload_hwdb() {
    run sudo systemd-hwdb update
    run sudo udevadm trigger --subsystem-match=input --action=change
}

if [[ "${1:-}" == "--check" ]]; then
    for src in "${SRCS[@]}"; do
        cmp -s "$src" "$HWDB_DIR/$(basename "$src")" || exit 1
    done
    for old in "${STALE[@]}"; do
        [[ -e "$old" ]] && exit 1
    done
    exit 0
fi
if [[ "${1:-}" == --uninstall ]]; then
    title "Keyboard remaps — uninstall"
    dests=()
    for src in "${SRCS[@]}"; do
        dest="$HWDB_DIR/$(basename "$src")"
        [[ -e "$dest" ]] && dests+=("$dest")
    done
    for old in "${STALE[@]}"; do
        [[ -e "$old" ]] && dests+=("$old")
    done
    [[ ${#dests[@]} -gt 0 ]] || { skip "No keyboard remap installed."; exit 0; }
    remove_files --sudo "${dests[@]}"
    reload_hwdb
    ok "Keyboard remaps removed: every key does what the keyboard sends again."
    exit 0
fi

title "Keyboard remaps"
if ! has_cmd systemd-hwdb || ! has_cmd udevadm; then
    skip "No udev here (systemd-hwdb, udevadm) — no remap to install."
    exit 0
fi
if ! can_sudo; then
    skip "No terminal to authenticate sudo — the remap is left as it is."
    exit 0
fi
ROOT_FILE_CHANGED=false
for src in "${SRCS[@]}"; do
    install_root_file 0644 "$src" "$HWDB_DIR/$(basename "$src")"
done
stale=()
for old in "${STALE[@]}"; do
    [[ -e "$old" ]] && stale+=("$old")
done
if [[ ${#stale[@]} -gt 0 ]]; then
    remove_files --sudo "${stale[@]}"
    ROOT_FILE_CHANGED=true
    ok "Old Epomaker TH66 Pro remap removed: its keys do what the board sends again."
fi
if [[ "$ROOT_FILE_CHANGED" == true ]]; then
    reload_hwdb
    ok "HHKB Hybrid: Power, Sleep and Print Screen keys now do nothing."
fi

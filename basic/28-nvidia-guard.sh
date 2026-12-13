#!/usr/bin/env bash
# nvidia-guard — on a PC with an NVIDIA card, an apt hook that never lets GRUB boot
# a kernel without its NVIDIA module (see updates/ble-nvidia-guard). Elsewhere it
# installs nothing, and removes the hook if an old run left it.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

# The overrides exist for the unit tests only.
GUARD="${BLE_NVIDIA_GUARD:-/usr/local/sbin/ble-nvidia-guard}"
CONF="${BLE_APT_CONF_D:-/etc/apt/apt.conf.d}/53ble-nvidia-guard"

title "NVIDIA guard (never boot a kernel without its NVIDIA module)"

# An NVIDIA display or 3D controller (PCI vendor 10de, class 03xx).
has_nvidia_gpu() { has_cmd lspci && lspci -n 2>/dev/null | grep -Eq ' 03[0-9a-f]{2}: 10de:'; }

if ! has_nvidia_gpu; then
    if [[ -e "$GUARD" || -e "$CONF" ]]; then
        if can_sudo; then
            # The pin it may have left goes first, while the script is still here.
            [[ -x "$GUARD" && "$DRY_RUN" != true ]] && sudo "$GUARD" --unpin || true
            remove_files --sudo "$CONF" "$GUARD"
        else
            skip "No NVIDIA card, but the hook is still here — run ./setup.sh from a terminal to remove it."
        fi
    else
        skip "No NVIDIA card here — nothing to guard."
    fi
    exit 0
fi

if ! can_sudo; then
    skip "No terminal to authenticate sudo — the NVIDIA guard is left as it is."
    exit 0
fi

install_root_file 0755 "$BLE_ROOT/updates/ble-nvidia-guard" "$GUARD" || exit 1
install_root_file 0644 "$BLE_ROOT/updates/53ble-nvidia-guard" "$CONF" || exit 1

# Check the kernels now, not only at the next apt run.
if [[ "$DRY_RUN" != true ]]; then
    sudo "$GUARD" || true
    ok "$("$GUARD" --status)"
fi
exit 0

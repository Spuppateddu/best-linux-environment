#!/usr/bin/env bash
# EasyEffects — a system-wide equalizer on PipeWire: every app's sound goes
# through it. Installs it, copies the presets in easyeffects/presets/, and
# starts it at login with no window. The first login loads EarPods.
# How to add a preset for other earphones: easyeffects/README.md.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

title "EasyEffects (equalizer)"
require_desktop "EasyEffects"

SRC="$BLE_ROOT/easyeffects"
PRESET_DIR="$HOME/.local/share/easyeffects/output"
START="$HOME/.local/bin/ble-easyeffects-start"
AUTOSTART="$HOME/.config/autostart/ble-easyeffects.desktop"

# ── 1. The package ───────────────────────────────────────────────────────────
# Ubuntu's own build (8.x, Qt). It needs PipeWire, which Ubuntu runs already.
if apt_installed easyeffects; then
    skip "easyeffects already installed."
else
    apt_ensure easyeffects
fi

# ── 2. The presets ───────────────────────────────────────────────────────────
# --seed: only ./setup.sh, the reset, puts the repo's copy back over a preset
# you changed and saved from the app (the old one is backed up). Presets you
# made yourself, with other names, are never touched.
for preset in "$SRC"/presets/*.json; do
    config_write "$PRESET_DIR/$(basename "$preset")" --seed < "$preset"
done

# ── 2b. Your own presets and autoload rules (git-ignored) ────────────────────
# easyeffects/local/ is for this PC only: presets made by hand for your own
# speakers (local/presets/) and autoload rules (local/autoload/), which pick a
# preset for one output, so EasyEffects switches on its own when you plug in
# or unplug something. See easyeffects/README.md.
LOCAL="${BLE_EQ_LOCAL:-$SRC/local}"
shopt -s nullglob
for preset in "$LOCAL"/presets/*.json; do
    config_write "$PRESET_DIR/$(basename "$preset")" --seed < "$preset"
done
for rule in "$LOCAL"/autoload/*.json; do
    config_write "$HOME/.local/share/easyeffects/autoload/output/$(basename "$rule")" --seed < "$rule"
done
shopt -u nullglob

# ── 3. Start at login, with no window ────────────────────────────────────────
# i3 runs `dex --autostart`, and dex starts everything in ~/.config/autostart.
link "$SRC/ble-easyeffects-start" "$START"
config_write "$AUTOSTART" < "$SRC/ble-easyeffects.desktop"

ok "EasyEffects ready — 'easyeffects' opens it, 'easyeffects -b 1' / '-b 2' turn the effects off / on."

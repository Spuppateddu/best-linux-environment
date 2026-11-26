#!/usr/bin/env bats
# basic/59-easyeffects.sh — installs EasyEffects, copies the presets, starts it at login.

load helpers

# bats runs one setup(): keep the shared one under another name and call it.
eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export BLE_PROFILE=desktop
}

@test "59-easyeffects: not installed, so apt installs it" {
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -q 'apt-get install.* easyeffects' "$FAKE_LOG"
}

@test "59-easyeffects: every preset in the repo lands in EasyEffects' output folder" {
    pkg_status easyeffects installed
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    for p in "$REPO"/easyeffects/presets/*.json; do
        cmp -s "$p" "$HOME/.local/share/easyeffects/output/$(basename "$p")"
    done
    [ -f "$HOME/.local/share/easyeffects/output/EarPods.json" ]
}

@test "59-easyeffects: a preset of your own, with another name, is left alone" {
    pkg_status easyeffects installed
    mkdir -p "$HOME/.local/share/easyeffects/output"
    echo '{"mine":true}' > "$HOME/.local/share/easyeffects/output/Mine.json"
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.local/share/easyeffects/output/Mine.json")" = '{"mine":true}' ]
}

@test "59-easyeffects: starts at login through dex, with the start script linked" {
    pkg_status easyeffects installed
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    [ "$(readlink "$HOME/.local/bin/ble-easyeffects-start")" = "$REPO/easyeffects/ble-easyeffects-start" ]
    grep -q 'ble-easyeffects-start' "$HOME/.config/autostart/ble-easyeffects.desktop"
}

@test "59-easyeffects: a second run changes nothing" {
    pkg_status easyeffects installed
    bash "$REPO/basic/59-easyeffects.sh" </dev/null
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" != *"wrote"* && "$output" != *"differed"* ]]
}

@test "59-easyeffects: server profile installs nothing" {
    export BLE_PROFILE=server
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    ! grep -q 'apt-get install' "$FAKE_LOG"
    [ ! -e "$HOME/.config/autostart/ble-easyeffects.desktop" ]
}

@test "autoeq-to-preset: the EarPods preset is what the script builds from the AutoEQ file" {
    command -v python3 >/dev/null || skip "no python3"
    out="$BATS_TEST_TMPDIR/ee"
    mkdir -p "$out"
    cp "$REPO/easyeffects/autoeq-to-preset.py" "$out/"
    python3 -I "$out/autoeq-to-preset.py" \
        "$REPO/easyeffects/autoeq/Apple EarPods (Innerfidelity) ParametricEQ.txt" EarPods
    cmp "$out/presets/EarPods.json" "$REPO/easyeffects/presets/EarPods.json"
    [ "$(ls "$out/presets")" = "EarPods.json" ]
}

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

@test "59-easyeffects: presets and autoload rules in local/ are installed" {
    pkg_status easyeffects installed
    export BLE_EQ_LOCAL="$BATS_TEST_TMPDIR/local"
    mkdir -p "$BLE_EQ_LOCAL/presets" "$BLE_EQ_LOCAL/autoload"
    echo '{"output":{}}' > "$BLE_EQ_LOCAL/presets/Mine.json"
    echo '{"preset-name":"Mine"}' > "$BLE_EQ_LOCAL/autoload/sink:Speakers.json"
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    cmp "$BLE_EQ_LOCAL/presets/Mine.json" "$HOME/.local/share/easyeffects/output/Mine.json"
    cmp "$BLE_EQ_LOCAL/autoload/sink:Speakers.json" "$HOME/.local/share/easyeffects/autoload/output/sink:Speakers.json"
}

@test "59-easyeffects: no local/ folder is fine, and installs no autoload rules" {
    pkg_status easyeffects installed
    export BLE_EQ_LOCAL="$BATS_TEST_TMPDIR/none"
    run bash "$REPO/basic/59-easyeffects.sh" </dev/null
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.local/share/easyeffects/autoload/output" ]
}

@test "autoeq-to-preset: a third argument picks the output folder" {
    command -v python3 >/dev/null || skip "no python3"
    out="$BATS_TEST_TMPDIR/out"
    python3 -I "$REPO/easyeffects/autoeq-to-preset.py" \
        "$REPO/easyeffects/autoeq/Apple EarPods (Innerfidelity) ParametricEQ.txt" EarPods "$out"
    cmp "$out/EarPods.json" "$REPO/easyeffects/presets/EarPods.json"
}

@test "easyeffects/local/ is git-ignored" {
    grep -qx 'easyeffects/local/' "$REPO/.gitignore"
}

@test "ble-easyeffects-start: the EasyEffects sink monitor follows the sink volume" {
    fake_cmd pgrep 'exit 0'
    fake_cmd pactl 'echo "96	easyeffects_sink	PipeWire"'
    fake_cmd easyeffects 'exit 0'
    fake_cmd pw-cli 'echo "pw-cli $*" >> "$FAKE_LOG"'
    mkdir -p "$HOME/.config/easyeffects/db"
    echo 'lastLoadedOutputPreset=EarPods' > "$HOME/.config/easyeffects/db/easyeffectsrc"
    run bash "$REPO/easyeffects/ble-easyeffects-start"
    [ "$status" -eq 0 ]
    grep -q 'pw-cli s easyeffects_sink Props .*"monitor.channel-volumes" true' "$FAKE_LOG"
}

#!/usr/bin/env bats
# basic/70-firefox.sh, section 5 — Firefox stays the browser xdg-open uses,
# even with Chrome installed. Run under DRY_RUN: the rest of the module writes
# apt repos and keyrings, which these fakes don't cover.

load helpers

eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export BLE_PROFILE=desktop DRY_RUN=true
    export BLE_APPS_DIR="$BATS_TEST_TMPDIR/apps"
    mkdir -p "$BLE_APPS_DIR"
    touch "$BLE_APPS_DIR/firefox.desktop"
    # FAKE_DEFAULT is what every `xdg-mime query default` answers.
    export FAKE_DEFAULT="google-chrome.desktop"
    fake_cmd xdg-mime 'if [[ "$1" == query ]]; then echo "$FAKE_DEFAULT"; else echo "xdg-mime $*" >> "$FAKE_LOG"; fi'
}

@test "70-firefox: Chrome holds the links, so Firefox is made the default for all of them" {
    run bash "$REPO/basic/70-firefox.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"would set:"*"firefox.desktop as default for x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml"* ]]
}

@test "70-firefox: Firefox already the default, nothing to change" {
    export FAKE_DEFAULT="firefox.desktop"
    run bash "$REPO/basic/70-firefox.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"Firefox is already the default browser."* ]]
}

@test "70-firefox: no firefox.desktop, the default browser is left alone" {
    rm "$BLE_APPS_DIR/firefox.desktop"
    run bash "$REPO/basic/70-firefox.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"firefox.desktop is not installed"* ]]
}

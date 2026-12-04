#!/usr/bin/env bats
# primary-monitor/b-primary-monitor and the i3 line basic/80-arandr.sh writes for it.

load helpers

# Builds a fake `xrandr --query` from the outputs given as "NAME connected|disconnected".
query() {
    echo 'Screen 0: minimum 8 x 8, current 3840 x 1200, maximum 32767 x 32767'
    local o
    for o in "$@"; do
        echo "${o% *} ${o#* } (normal left inverted right x axis y axis)"
        [[ "${o#* }" == connected ]] && echo '   1920x1200     59.95*+'
    done
}

eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    # --query prints the screen; anything else is a change, logged.
    fake_cmd xrandr '[[ "$1" == --query ]] && { printf "%s\n" "$XRANDR_QUERY"; exit 0; }
        echo "xrandr $*" >> "$FAKE_LOG"'
    # i3 is running: log what it is told.
    fake_cmd i3-msg '[[ "$1" == -t ]] && exit 0; echo "i3-msg $*" >> "$FAKE_LOG"'
}

@test "primary-monitor: laptop + one monitor: the monitor is primary, laptop on its right" {
    export XRANDR_QUERY="$(query 'eDP-1 connected' 'HDMI-1 connected' 'DP-1 disconnected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    [ "$status" -eq 0 ]
    grep -qx 'xrandr --output HDMI-1 --auto --primary --pos 0x0 --output eDP-1 --auto --right-of HDMI-1' "$FAKE_LOG"
}

@test "primary-monitor: DP wins over HDMI, whatever order xrandr lists them" {
    export XRANDR_QUERY="$(query 'eDP-1 connected' 'HDMI-1 connected' 'DP-1 connected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    [ "$status" -eq 0 ]
    grep -qx 'xrandr --output DP-1 --auto --primary --pos 0x0 --output HDMI-1 --auto --right-of DP-1 --output eDP-1 --auto --right-of HDMI-1' "$FAKE_LOG"
}

@test "primary-monitor: DVI counts like DP" {
    export XRANDR_QUERY="$(query 'HDMI-1 connected' 'DVI-I-1 connected' 'eDP-1 connected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    grep -q 'xrandr --output DVI-I-1 --auto --primary' "$FAKE_LOG"
}

@test "primary-monitor: workspace 1 goes to the primary, 2 to the laptop" {
    export XRANDR_QUERY="$(query 'eDP-1 connected' 'DP-1 connected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    grep -qx 'i3-msg workspace number 1; move workspace to output DP-1; workspace number 2; move workspace to output eDP-1; workspace number 1' "$FAKE_LOG"
}

@test "primary-monitor: laptop alone is left alone" {
    export XRANDR_QUERY="$(query 'eDP-1 connected' 'HDMI-1 disconnected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "primary-monitor: a desktop (no laptop screen) is left alone" {
    export XRANDR_QUERY="$(query 'DP-4 connected' 'DP-2 connected' 'HDMI-0 connected')"
    run "$REPO/primary-monitor/b-primary-monitor"
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "primary-monitor: the arandr module runs it once per login (exec, not exec_always)" {
    mkdir -p "$HOME/.i3rc"
    pkg_status arandr installed
    local copy="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$copy/basic" "$copy/max-hz" "$copy/primary-monitor"
    cp -r "$REPO/lib" "$copy/"
    cp "$REPO/basic/80-arandr.sh" "$copy/basic/"
    cp "$REPO/max-hz/b-max-hz" "$copy/max-hz/"
    cp "$REPO/primary-monitor/b-primary-monitor" "$copy/primary-monitor/"
    BLE_PROFILE=desktop run bash "$copy/basic/80-arandr.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -qx 'exec --no-startup-id ~/.local/bin/b-primary-monitor' "$HOME/.i3rc/11-primary-monitor.local"
    [ -L "$HOME/.local/bin/b-primary-monitor" ]
}

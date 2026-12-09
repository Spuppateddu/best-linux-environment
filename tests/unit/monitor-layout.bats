#!/usr/bin/env bats
# monitor-layout/b-monitor-layout and the i3 line basic/80-arandr.sh writes for it.

load helpers

# Two monitors on, side by side; DP-4 primary.
CURRENT='Screen 0: minimum 8 x 8, current 6000 x 1440, maximum 32767 x 32767
HDMI-0 disconnected (normal left inverted right x axis y axis)
DP-2 connected 3440x1440+0+0 (normal left inverted right x axis y axis) 798mm x 334mm
   3440x1440     59.97*+ 100.00
   1920x1080     60.00
DP-4 connected primary 2560x1440+3440+0 (normal left inverted right x axis y axis) 700mm x 390mm
   2560x1440    120.00*+ 164.96
   1920x1080     60.00'

# verbose EDID1 EDID2  — what `xrandr --verbose --current` says about the monitors.
verbose() {
    printf '%s\n' 'Screen 0: minimum 8 x 8' \
        'HDMI-0 disconnected (normal left inverted right x axis y axis)' \
        'DP-2 connected 3440x1440+0+0 (0x1c0) normal (normal left inverted right x axis y axis)' \
        '	Identifier: 0x1bf' '	EDID: ' "		00ffffffffffff00$1" '		0102030405060708' \
        '	BorderDimensions: 4' \
        'DP-4 connected primary 2560x1440+3440+0 (0x1d0) normal (normal left inverted right x axis y axis)' \
        '	EDID: ' "		00ffffffffffff00$2" '	BorderDimensions: 4'
}

SAVED='--output DP-2 --mode 3440x1440 --rate 59.97 --pos 0x0 --rotate normal
--output DP-4 --mode 2560x1440 --rate 120.00 --pos 3440x0 --rotate normal --primary'

# SAVED at each resolution's highest rate: what restore asks for.
MAXED='--output DP-2 --mode 3440x1440 --rate 100.00 --pos 0x0 --rotate normal
--output DP-4 --mode 2560x1440 --rate 164.96 --pos 3440x0 --rotate normal --primary'

eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export XDG_CONFIG_HOME="$HOME/.config" XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR"
    export DISPLAY=:0 B_MONITOR_LAYOUT_INTERVAL=0.2
    export STATE="$BATS_TEST_TMPDIR/xr"
    mkdir -p "$STATE"
    printf '%s\n' "$CURRENT" > "$STATE/current"
    verbose aaaa bbbb > "$STATE/verbose"
    # Reads print the state files; a file "stop" makes X go away; a change is logged.
    fake_cmd xrandr '[[ -e "$STATE/stop" ]] && exit 1
        [[ "$1" == --verbose ]] && { cat "$STATE/verbose"; exit 0; }
        [[ "$1" == --current ]] && { cat "$STATE/current"; exit 0; }
        echo "xrandr $*" >> "$FAKE_LOG"'
    fake_cmd b-primary-monitor 'echo "b-primary-monitor" >> "$FAKE_LOG"'
}

layouts() { cat "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout 2>/dev/null; }

@test "monitor-layout: save writes every monitor's mode, rate, position and primary" {
    run "$REPO/monitor-layout/b-monitor-layout" save
    [ "$status" -eq 0 ]
    [ "$(layouts | grep -v '^#')" == "$SAVED" ]
    layouts | grep -qx '# Monitors: DP-2 DP-4'
}

@test "monitor-layout: a monitor that is off, or turned on its side, is saved so" {
    sed -i 's/^DP-2 connected 3440x1440+0+0 (normal/DP-2 connected 1440x3440+0+0 left (normal/; s/^HDMI-0 disconnected/HDMI-0 connected/' "$STATE/current"
    run "$REPO/monitor-layout/b-monitor-layout" save
    [ "$status" -eq 0 ]
    layouts | grep -qx -- '--output HDMI-0 --off'
    layouts | grep -qx -- '--output DP-2 --mode 3440x1440 --rate 59.97 --pos 0x0 --rotate left'
}

@test "monitor-layout: restore puts the saved layout back, at the highest refresh rate" {
    "$REPO/monitor-layout/b-monitor-layout" save
    # After a reboot X started both at 60 Hz, DP-2 on the right.
    sed -i 's/59.97\*+ 100.00/59.97 + 100.00*/' "$STATE/current"
    sed -i 's/^   3440x1440     59.97 + 100.00\*/   3440x1440     59.97*+ 100.00/' "$STATE/current"
    sed -i 's/120.00\*+/120.00 +/; s/^   1920x1080     60.00$/   1920x1080     60.00*/' "$STATE/current"
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    grep -qx "xrandr $(tr '\n' ' ' <<< "$MAXED" | sed 's/ $//')" "$FAKE_LOG"
}

@test "monitor-layout: restore leaves the layout alone when it is already the saved one" {
    sed -i 's/59.97\*+ 100.00/59.97 + 100.00*/; s/120.00\*+ 164.96/120.00 + 164.96*/' "$STATE/current"
    "$REPO/monitor-layout/b-monitor-layout" save
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "monitor-layout: other monitors on the same ports do not get that layout" {
    "$REPO/monitor-layout/b-monitor-layout" save
    verbose cccc bbbb > "$STATE/verbose"
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    # Never seen: the best layout, then saved as a second set.
    grep -qx 'b-primary-monitor' "$FAKE_LOG"
    ! grep -q '^xrandr' "$FAKE_LOG"
    [ "$(ls "$XDG_CONFIG_HOME/b-monitor-layout" | wc -l)" -eq 2 ]
}

@test "monitor-layout: a saved rate the monitor does not list for that mode stays" {
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/--mode 2560x1440 --rate 120.00/--mode 1280x720 --rate 50.00/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    grep -q '^xrandr .*--output DP-4 --mode 1280x720 --rate 50.00 ' "$FAKE_LOG"
    grep -q '^xrandr .*--output DP-2 --mode 3440x1440 --rate 100.00 ' "$FAKE_LOG"
}

@test "monitor-layout: a refused saved layout falls back to the best one" {
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/120.00 --pos/60.00 --pos/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    fake_cmd xrandr '[[ "$1" == --verbose ]] && { cat "$STATE/verbose"; exit 0; }
        [[ "$1" == --current ]] && { cat "$STATE/current"; exit 0; }
        exit 1'
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    grep -qx 'b-primary-monitor' "$FAKE_LOG"
}

@test "monitor-layout: at login it restores, then saves a change made later" {
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/120.00 --pos/60.00 --pos/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    "$REPO/monitor-layout/b-monitor-layout" 3>&- &
    sleep 1
    # Saved at 60 Hz, restored at the best rate of that resolution.
    grep -q '^xrandr .*--rate 164.96 --pos 3440x0' "$FAKE_LOG"
    # The user picks 164.96 Hz in ARandR.
    sed -i 's/120.00\*+ 164.96/120.00 + 164.96*/' "$STATE/current"
    sleep 1
    touch "$STATE/stop"
    wait
    layouts | grep -q -- '--rate 164.96 --pos 3440x0'
}

@test "monitor-layout: a known set of monitors plugged in while it runs gets its layout back" {
    # Remember a layout for DP-2 alone.
    sed -i 's/^DP-4 connected primary 2560x1440+3440+0/DP-4 disconnected/' "$STATE/current"
    verbose aaaa bbbb | sed '/^DP-4/,$d' > "$STATE/verbose"
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/--rate 59.97/--rate 100.00/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    # Now both are connected; DP-2 is plugged out, then back in.
    printf '%s\n' "$CURRENT" > "$STATE/current"; verbose aaaa bbbb > "$STATE/verbose"
    "$REPO/monitor-layout/b-monitor-layout" watch 3>&- &
    sleep 0.6
    sed -i 's/^DP-4 connected primary 2560x1440+3440+0/DP-4 disconnected/' "$STATE/current"
    verbose aaaa bbbb | sed '/^DP-4/,$d' > "$STATE/verbose"
    sleep 1
    touch "$STATE/stop"
    wait
    grep -qx 'xrandr --output DP-2 --mode 3440x1440 --rate 100.00 --pos 0x0 --rotate normal' "$FAKE_LOG"
}

@test "monitor-layout: a second run in the same session only saves" {
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/120.00 --pos/60.00 --pos/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    run flock "$XDG_RUNTIME_DIR/b-monitor-layout-0.lock" "$REPO/monitor-layout/b-monitor-layout"
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
    layouts | grep -q -- '--rate 120.00 --pos 3440x0'
}

@test "monitor-layout: the arandr module runs it at every i3 login, instead of the old two" {
    mkdir -p "$HOME/.i3rc"
    echo old > "$HOME/.i3rc/11-max-hz.local"
    echo old > "$HOME/.i3rc/11-primary-monitor.local"
    pkg_status arandr installed
    # The repo is mounted read-only and the module chmods the scripts: run a copy.
    local copy="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$copy/basic" "$copy/max-hz" "$copy/primary-monitor" "$copy/monitor-layout"
    cp -r "$REPO/lib" "$copy/"
    cp "$REPO/basic/80-arandr.sh" "$copy/basic/"
    cp "$REPO/max-hz/b-max-hz" "$copy/max-hz/"
    cp "$REPO/primary-monitor/b-primary-monitor" "$copy/primary-monitor/"
    cp "$REPO/monitor-layout/b-monitor-layout" "$copy/monitor-layout/"
    BLE_PROFILE=desktop run bash "$copy/basic/80-arandr.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -qx 'exec_always --no-startup-id ~/.local/bin/b-monitor-layout' "$HOME/.i3rc/11-monitor-layout.local"
    [ ! -e "$HOME/.i3rc/11-max-hz.local" ]
    [ ! -e "$HOME/.i3rc/11-primary-monitor.local" ]
    [ -L "$HOME/.local/bin/b-monitor-layout" ]
    [ -L "$HOME/.local/bin/b-max-hz" ]
    [ -L "$HOME/.local/bin/b-primary-monitor" ]
}

@test "monitor-layout: at login it paints the wallpaper again for the restored layout" {
    fake_cmd b-wallpaper 'echo "b-wallpaper $*" >> "$FAKE_LOG"'
    "$REPO/monitor-layout/b-monitor-layout" save
    sed -i 's/120.00 --pos/60.00 --pos/' "$XDG_CONFIG_HOME"/b-monitor-layout/*.layout
    "$REPO/monitor-layout/b-monitor-layout" 3>&- &
    sleep 0.6
    touch "$STATE/stop"
    wait
    # After xrandr, never before: feh must see the new monitors.
    [ "$(grep -n '^xrandr ' "$FAKE_LOG" | cut -d: -f1)" -lt "$(grep -n '^b-wallpaper restore$' "$FAKE_LOG" | cut -d: -f1)" ]
}

@test "monitor-layout: a layout changed while it watches paints the wallpaper again" {
    fake_cmd b-wallpaper 'echo "b-wallpaper $*" >> "$FAKE_LOG"'
    "$REPO/monitor-layout/b-monitor-layout" watch 3>&- &
    sleep 0.6
    [ ! -s "$FAKE_LOG" ]
    sed -i 's/120.00\*+ 164.96/120.00 + 164.96*/' "$STATE/current"
    sleep 1
    touch "$STATE/stop"
    wait
    grep -qx 'b-wallpaper restore' "$FAKE_LOG"
}

# Laptop screen on its own, turned off: what X says after the external monitor that
# was the only one on is unplugged.
LAPTOP_OFF='Screen 0: minimum 8 x 8, current 1920 x 1080, maximum 32767 x 32767
eDP-1 connected (normal left inverted right x axis y axis) 344mm x 194mm
   1920x1080     60.00 +  165.00
HDMI-1 disconnected 1920x1080+0+0 (normal left inverted right x axis y axis)'
laptop_off() {
    printf '%s\n' "$LAPTOP_OFF" > "$STATE/current"
    printf '%s\n' 'Screen 0: minimum 8 x 8' \
        'eDP-1 connected (normal left inverted right x axis y axis)' \
        '	EDID: ' '		00ffffffffffff00eeee' '	BorderDimensions: 4' \
        'HDMI-1 disconnected (normal left inverted right x axis y axis)' > "$STATE/verbose"
}

@test "monitor-layout: a layout with every monitor off is never saved" {
    laptop_off
    run "$REPO/monitor-layout/b-monitor-layout" save
    [ "$status" -eq 0 ]
    [ -z "$(layouts)" ]
}

@test "monitor-layout: a saved layout with every monitor off is not restored, the laptop screen goes on" {
    laptop_off
    mkdir -p "$XDG_CONFIG_HOME/b-monitor-layout"
    file="$XDG_CONFIG_HOME/b-monitor-layout/$(printf '%s\n' 'eDP-1 00ffffffffffff00eeee' | md5sum | cut -c1-16).layout"
    printf '%s\n' '# old, from before the fix' '--output eDP-1 --off' > "$file"
    run "$REPO/monitor-layout/b-monitor-layout" restore
    [ "$status" -eq 0 ]
    ! grep -qx 'xrandr --output eDP-1 --off' "$FAKE_LOG"
    grep -qx 'xrandr --output eDP-1 --auto --primary' "$FAKE_LOG"
}

@test "monitor-layout: unplugging the only monitor on while it watches turns the laptop screen on" {
    "$REPO/monitor-layout/b-monitor-layout" watch 3>&- &
    sleep 0.6
    laptop_off
    sleep 1
    touch "$STATE/stop"
    wait
    grep -qx 'xrandr --output eDP-1 --auto --primary' "$FAKE_LOG"
    ! layouts | grep -q -- '--output eDP-1 --off'
}

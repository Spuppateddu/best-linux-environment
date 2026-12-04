#!/usr/bin/env bats
# max-hz/b-max-hz: best standard resolution, then highest refresh rate.

load helpers

# What `xrandr --query` printed on a PC with one monitor on at 59.98 Hz (it can do
# 74.99) and one plugged in but off. 2560x1080 is already its biggest resolution.
XRANDR_QUERY='Screen 0: minimum 8 x 8, current 2560 x 1080, maximum 32767 x 32767
HDMI-0 disconnected (normal left inverted right x axis y axis)
DP-2 connected (normal left inverted right x axis y axis)
   3440x1440     59.97 + 100.00
   1920x1080     60.00    59.94    50.00
DP-4 connected primary 2560x1080+0+0 (normal left inverted right x axis y axis) 797mm x 334mm
   2560x1080     59.98*+  74.99    59.94    50.00
   1920x1080     60.00    59.94    50.00
   1280x1024     75.02    60.02
DP-5 disconnected (normal left inverted right x axis y axis)'

# bats runs one setup(): keep the shared one under another name and call it.
eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    export XRANDR_QUERY
    # --query prints the screen; anything else is a change, logged.
    fake_cmd xrandr '[[ "$1" == --query ]] && { printf "%s\n" "$XRANDR_QUERY"; exit 0; }
        echo "xrandr $*" >> "$FAKE_LOG"'
}

@test "max-hz: a monitor at 60 Hz goes to its highest rate" {
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    grep -qx 'xrandr --output DP-4 --mode 2560x1080 --rate 74.99 --pos 0x0' "$FAKE_LOG"
    [[ "$output" == *"DP-4: 2560x1080 59.98 Hz → 2560x1080 74.99 Hz"* ]]
}

@test "max-hz: a monitor that is off stays off" {
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    ! grep -q 'DP-2' "$FAKE_LOG"
}

@test "max-hz: rates of another resolution do not count" {
    # 1280x1024 offers 75.02, more than 74.99, but it is not the best resolution.
    run "$REPO/max-hz/b-max-hz"
    ! grep -q '75.02' "$FAKE_LOG"
}

@test "max-hz: a monitor already at its best resolution and rate is left alone" {
    XRANDR_QUERY="${XRANDR_QUERY/59.98\*+  74.99/59.98 +  74.99*}"
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
    [[ "$output" == *"DP-4: already at 2560x1080 74.99 Hz"* ]]
}

@test "max-hz: a monitor below its best resolution goes to the biggest one" {
    # What romolo printed: DP-4 started at 1920x1080 though it can do 2560x1440.
    XRANDR_QUERY='Screen 0: minimum 8 x 8, current 5360 x 1440, maximum 32767 x 32767
DP-2 connected 3440x1440+1920+0 (normal left inverted right x axis y axis) 798mm x 334mm
   3440x1440     59.97 + 100.00*
   1920x1080     60.00    59.94    50.00
DP-4 connected primary 1920x1080+0+0 (normal left inverted right x axis y axis) 700mm x 390mm
   2560x1440    120.00 + 164.96   143.97    59.95
   1920x1080     60.00*   59.94    50.00'
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    # Left to right as before, DP-2 moved right so the two do not overlap.
    grep -qx 'xrandr --output DP-4 --mode 2560x1440 --rate 164.96 --pos 0x0 --output DP-2 --mode 3440x1440 --rate 100.00 --pos 2560x0' "$FAKE_LOG"
}

@test "max-hz: interlaced and custom-named modes are not standard" {
    XRANDR_QUERY='Screen 0: minimum 8 x 8
HDMI-1 connected 1920x1080+0+0 (normal left inverted right x axis y axis)
   1920x1080     60.00*+
   3840x2160i    30.00
   4096x2160_custom  30.00'
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "max-hz: a monitor on its side counts its height as width in the row" {
    XRANDR_QUERY='Screen 0: minimum 8 x 8
DP-1 connected 1080x1920+0+0 left (normal left inverted right x axis y axis)
   2560x1440     59.95 +
   1920x1080     60.00*
DP-2 connected 1920x1080+1080+0 (normal left inverted right x axis y axis)
   1920x1080     60.00*+'
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    grep -qx 'xrandr --output DP-1 --mode 2560x1440 --rate 59.95 --pos 0x0 --output DP-2 --mode 1920x1080 --rate 60.00 --pos 1440x0' "$FAKE_LOG"
}

@test "max-hz: monitors not in one row keep their positions" {
    XRANDR_QUERY='Screen 0: minimum 8 x 8
DP-1 connected 1920x1080+0+0 (normal left inverted right x axis y axis)
   2560x1440     59.95 +
   1920x1080     60.00*
DP-2 connected 1920x1080+0+1440 (normal left inverted right x axis y axis)
   1920x1080     60.00*+'
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 0 ]
    grep -qx 'xrandr --output DP-1 --mode 2560x1440 --rate 59.95 --pos 0x0 --output DP-2 --mode 1920x1080 --rate 60.00 --pos 0x1440' "$FAKE_LOG"
}

@test "max-hz: no monitor on stops with an error" {
    XRANDR_QUERY='Screen 0: minimum 8 x 8
DP-2 connected (normal left inverted right x axis y axis)
   3440x1440     59.97 + 100.00'
    run "$REPO/max-hz/b-max-hz"
    [ "$status" -eq 1 ]
}

#!/usr/bin/env bats
# basic/99-font-sizes.sh, run against a temp fonts.local.

load helpers

# run_sizes LINES...  — fonts.local holds LINES; the repos import every file.
run_sizes() {
    printf '%s\n' "$@" > "$BATS_TEST_TMPDIR/fonts.local"
    mkdir -p "$HOME/.i3rc/gtk" "$HOME/.i3rc/eww" "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"
    printf '%s\n' 'include ~/.i3rc/*.local' 'exec dunst -config ~/.i3rc/dunst/size.local.conf' > "$HOME/.i3rc/config"
    echo '@import url("size.local.css");' > "$HOME/.i3rc/gtk/gtk.css"
    echo '@import "size.local.scss";' > "$HOME/.i3rc/eww/eww.scss"
    BLE_FONTS_LOCAL="$BATS_TEST_TMPDIR/fonts.local" BLE_PROFILE=desktop \
        run bash "$REPO/basic/99-font-sizes.sh" </dev/null
}

@test "99-font-sizes: the GTK size goes on the windows, not on every widget" {
    # `*` in user CSS beats the eww bar's own sizes, so its icons never grew.
    run_sizes BLE_SIZE_GTK=9
    [ "$status" -eq 0 ]
    for d in gtk-3.0 gtk-4.0; do
        grep -qx 'window, tooltip { font-size: 9pt; }' "$HOME/.config/$d/size.local.css"
        ! grep -q '^\* {' "$HOME/.config/$d/size.local.css"
    done
}

@test "99-font-sizes: bar icons are the bar size plus 4, on buttons too" {
    run_sizes BLE_SIZE_BAR=11
    [ "$status" -eq 0 ]
    grep -qx '\* { font-size: 11px; }' "$HOME/.i3rc/eww/size.local.scss"
    grep -qx '.icon, .icon \* { font-size: 15px; }' "$HOME/.i3rc/eww/size.local.scss"
}

@test "99-font-sizes: dunst reloads the files it started with, so the frame colour stays" {
    # Naming the files on the reload left out the colour one: frames went orange.
    fake_cmd i3-msg 'exit 0'
    fake_cmd dunstctl 'echo "dunstctl $*" >> "$FAKE_LOG"'
    mkdir -p "$HOME/.i3rc/dunst"
    export DISPLAY=:0
    run_sizes BLE_SIZE_DUNST=9
    [ "$status" -eq 0 ]
    grep -qx 'font = .* 9' "$HOME/.i3rc/dunst/size.local.conf"
    grep -qxE 'dunstctl reload ?' "$FAKE_LOG"
}

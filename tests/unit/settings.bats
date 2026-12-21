#!/usr/bin/env bats
# basic/95-settings.sh, run against a temp settings.local with i3-msg faked.

load helpers

# run_settings LINES...  — settings.local holds LINES; ~/.i3rc includes *.local.
# The example is empty unless a test writes one, so nothing is filled in.
run_settings() {
    printf '%s\n' "$@" > "$BATS_TEST_TMPDIR/settings.local"
    touch "$BATS_TEST_TMPDIR/settings.local.example"
    mkdir -p "$HOME/.i3rc"
    echo 'include ~/.i3rc/*.local' > "$HOME/.i3rc/config"
    fake_cmd i3-msg 'echo "i3-msg $*" >> "$FAKE_LOG"'
    BLE_SETTINGS_LOCAL="$BATS_TEST_TMPDIR/settings.local" \
    BLE_ALIASES_LOCAL="$BATS_TEST_TMPDIR/aliases.local" \
    BLE_SETTINGS_EXAMPLE="$BATS_TEST_TMPDIR/settings.local.example" \
    BLE_PROFILE="${BLE_PROFILE:-desktop}" \
        run bash "$REPO/basic/95-settings.sh" </dev/null
}

@test "95-settings: the split indicator is the border colour, so no edge shows" {
    # 92 is a dark purple: white title text, but the indicator stays purple.
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    grep -qx 'client.focused          #8700d7 #8700d7 #ffffff #8700d7 #8700d7' "$HOME/.i3rc/06-colors.local"
}

@test "95-settings: tmux's list highlight takes i3's focused colour" {
    mkdir -p "$HOME/.tmuxrc"
    echo 'source-file -q "$HOME/.tmuxrc/colors.local.conf"' > "$HOME/.tmuxrc/config"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    grep -qx 'set -g mode-style "bg=#8700d7,fg=#ffffff"' "$HOME/.tmuxrc/colors.local.conf"
}

@test "95-settings: tmux's current window and pane take i3's focused colour" {
    mkdir -p "$HOME/.tmuxrc"
    echo 'source-file -q "$HOME/.tmuxrc/colors.local.conf"' > "$HOME/.tmuxrc/config"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    grep -qx 'set -g window-status-current-format "#\[fg=#ffffff\]#\[bg=#8700d7\] #I#{?#{@name_hidden},, #W} "' \
        "$HOME/.tmuxrc/colors.local.conf"
    grep -qx "set -g pane-active-border-style 'fg=#8700d7,bold'" "$HOME/.tmuxrc/colors.local.conf"
}

@test "95-settings: tmux's session name takes i3's unfocused colour, the focused one under prefix" {
    mkdir -p "$HOME/.tmuxrc"
    echo 'source-file -q "$HOME/.tmuxrc/colors.local.conf"' > "$HOME/.tmuxrc/config"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    grep -qF 'status-left "#[bg=#005f00]#[fg=#ffffff]#{?client_prefix,#[bg=#8700d7]#[fg=#ffffff],} ' \
        "$HOME/.tmuxrc/colors.local.conf"
}

@test "95-settings: a server rolls both colours too, so tmux is coloured" {
    mkdir -p "$HOME/.tmuxrc"
    echo 'source-file -q "$HOME/.tmuxrc/colors.local.conf"' > "$HOME/.tmuxrc/config"
    BLE_PROFILE=server run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    grep -q '^BLE_PRIMARY_COLOR=' "$BATS_TEST_TMPDIR/settings.local"
    grep -q '^BLE_SECONDARY_COLOR=' "$BATS_TEST_TMPDIR/settings.local"
    grep -q '^set -g mode-style "bg=#' "$HOME/.tmuxrc/colors.local.conf"
    grep -qF '#{?client_prefix,#[bg=#' "$HOME/.tmuxrc/colors.local.conf"
}

@test "95-settings: a #rrggbb colour lands as is in i3 and tmux" {
    mkdir -p "$HOME/.tmuxrc"
    echo 'source-file -q "$HOME/.tmuxrc/colors.local.conf"' > "$HOME/.tmuxrc/config"
    run_settings BLE_PRIMARY_COLOR=#0F3D7C BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx 'client.focused          #0f3d7c #0f3d7c #ffffff #0f3d7c #0f3d7c' "$HOME/.i3rc/06-colors.local"
    grep -qx 'set -g mode-style "bg=#0f3d7c,fg=#ffffff"' "$HOME/.tmuxrc/colors.local.conf"
    # Set by hand, so nothing is rolled over it.
    [ "$(grep -c '^BLE_PRIMARY_COLOR=' "$BATS_TEST_TMPDIR/settings.local")" -eq 1 ]
}

@test "95-settings: a #rrggbb cursor lands as is, with readable text on it" {
    mkdir -p "$HOME/.alacritty"
    printf 'import = ["~/.alacritty/colors.local.toml"]\n' > "$HOME/.alacritty/alacritty.toml"
    run_settings BLE_PRIMARY_COLOR=#0f3d7c BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx "cursor = '0x0f3d7c'" "$HOME/.alacritty/colors.local.toml"
    grep -qx "text = '0xffffff'" "$HOME/.alacritty/colors.local.toml"
}

@test "95-settings: the terminal selection takes i3's focused colour" {
    mkdir -p "$HOME/.alacritty"
    printf 'import = ["~/.alacritty/colors.local.toml"]\n' > "$HOME/.alacritty/alacritty.toml"
    run_settings BLE_PRIMARY_COLOR=#0f3d7c BLE_SECONDARY_COLOR=#fdb825
    [ "$status" -eq 0 ]
    f="$HOME/.alacritty/colors.local.toml"
    grep -qx '\[colors.selection\]' "$f"
    grep -qx "background = '0x0f3d7c'" "$f"
    grep -qx "text = '0xffffff'" "$f"
}

@test "95-settings: Claude's selection takes i3's focused colour, picked while the theme is auto" {
    mkdir -p "$HOME/.local/bin" "$HOME/.claude"
    printf '#!/bin/sh\n' > "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
    printf '{\n  "theme": "auto",\n  "hooks": {}\n}\n' > "$HOME/.claude/settings.json"
    run_settings BLE_PRIMARY_COLOR=#00401a BLE_SECONDARY_COLOR=#d8cfa8
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    [ "$(jq -r '.overrides.selectionBg' "$HOME/.claude/themes/ble-focus.json")" = "#00401a" ]
    [ "$(jq -r .base "$HOME/.claude/themes/ble-focus.json")" = dark ]
    [ "$(jq -r .theme "$HOME/.claude/settings.json")" = "custom:ble-focus" ]
    [ "$(jq -c .hooks "$HOME/.claude/settings.json")" = "{}" ]
}

@test "95-settings: a light focused colour is darkened for Claude's selection, so its light text reads" {
    mkdir -p "$HOME/.local/bin" "$HOME/.claude"
    printf '#!/bin/sh\n' > "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
    run_settings BLE_PRIMARY_COLOR=#fdb825 BLE_SECONDARY_COLOR=#9a1115
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    [ "$(jq -r '.overrides.selectionBg' "$HOME/.claude/themes/ble-focus.json")" = "#8b6514" ]
}

@test "95-settings: a Claude theme picked with /theme is left alone" {
    mkdir -p "$HOME/.local/bin" "$HOME/.claude"
    printf '#!/bin/sh\n' > "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
    echo '{"theme": "light"}' > "$HOME/.claude/settings.json"
    run_settings BLE_PRIMARY_COLOR=#00401a BLE_SECONDARY_COLOR=#d8cfa8
    [ "$status" -eq 0 ]
    [ "$(jq -r .theme "$HOME/.claude/settings.json")" = light ]
    [ -f "$HOME/.claude/themes/ble-focus.json" ]
}

@test "95-settings: no Claude Code, no Claude theme" {
    run_settings BLE_PRIMARY_COLOR=#00401a BLE_SECONDARY_COLOR=#d8cfa8
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.claude/themes/ble-focus.json" ]
}

@test "95-settings: a #rrggbb prompt is exact on truecolor, the nearest 256 elsewhere" {
    mkdir -p "$HOME/.bash" "$HOME/.zsh"; touch "$HOME/.bash/bashrc" "$HOME/.zsh/zshrc"
    # user@host takes the secondary colour, the path the primary one.
    run_settings BLE_SECONDARY_COLOR=#0f3d7c BLE_PRIMARY_COLOR=178
    [ "$status" -eq 0 ]
    b="$HOME/.bash/bash-ble.local"; z="$HOME/.zsh/zsh-ble.local"
    grep -qF '\033[1;38;2;15;61;124m\]\u@\h' "$b"
    grep -qF '\033[1;38;5;24m\]\u@\h' "$b"     # #0f3d7c's nearest of the 256
    grep -qF '\033[1;38;5;178m\]\w' "$b"        # a number is the same either way
    grep -qF "uc='#0f3d7c'; pc='178'" "$z"
    grep -qF "uc='24'; pc='178'" "$z"
    bash -n "$b"
}

@test "95-settings: a colour that is neither 0-255 nor #rrggbb is warned about and rolled" {
    run_settings BLE_PRIMARY_COLOR=#12345
    [ "$status" -eq 0 ]
    [[ "$output" == *"not a number 0-255 or a #rrggbb colour"* ]]
    grep -q '^BLE_PRIMARY_COLOR=[0-9]' "$BATS_TEST_TMPDIR/settings.local"
}

@test "95-settings: a number and the hex it paints count as the same colour" {
    # 24 paints #005f87: the two colours would be one.
    run_settings BLE_PRIMARY_COLOR=24 BLE_SECONDARY_COLOR=#005f87
    [ "$status" -eq 0 ]
    [[ "$output" == *"they must differ"* ]]
    [ "$(grep '^BLE_SECONDARY_COLOR=' "$BATS_TEST_TMPDIR/settings.local" | tail -1)" != 'BLE_SECONDARY_COLOR=#005f87' ]
}

@test "95-settings: an old colour key is warned about, skipped, and the two new ones rolled" {
    mkdir -p "$HOME/.alacritty"
    printf 'import = ["~/.alacritty/colors.local.toml"]\n' > "$HOME/.alacritty/alacritty.toml"
    run_settings BLE_I3_BORDER_COLOR=#0f3d7c BLE_CURSOR_COLOR=#0f3d7c
    [ "$status" -eq 0 ]
    [[ "$output" == *"'BLE_I3_BORDER_COLOR' is no longer read"* ]]
    [[ "$output" == *"'BLE_CURSOR_COLOR' is no longer read"* ]]
    grep -q '^BLE_PRIMARY_COLOR=[0-9]' "$BATS_TEST_TMPDIR/settings.local"
    grep -q '^BLE_SECONDARY_COLOR=[0-9]' "$BATS_TEST_TMPDIR/settings.local"
    ! grep -q "0x0f3d7c" "$HOME/.alacritty/colors.local.toml"
}

@test "95-settings: the prompt path and the cursor take the primary colour, user@host the secondary" {
    mkdir -p "$HOME/.bash" "$HOME/.zsh" "$HOME/.alacritty"; touch "$HOME/.bash/bashrc" "$HOME/.zsh/zshrc"
    printf 'import = ["~/.alacritty/colors.local.toml"]\n' > "$HOME/.alacritty/alacritty.toml"
    run_settings BLE_PRIMARY_COLOR=#fdb825 BLE_SECONDARY_COLOR=#9a1115
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    grep -qF "uc='#9a1115'; pc='#fdb825'" "$HOME/.zsh/zsh-ble.local"
    grep -qx "cursor = '0xfdb825'" "$HOME/.alacritty/colors.local.toml"
}

# fake_desktop_mode [BODY]  — a desktop_mode.sh whose flags are the 90- file
# (tiling) and the 85- file (layers), as the real one; BODY replaces how it switches.
fake_desktop_mode() {
    local body='rm -f "$F" "$L"; case "$1" in tiling) touch "$F" ;; layers) touch "$L" ;; esac'
    mkdir -p "$HOME/.i3rc/scripts"
    cat > "$HOME/.i3rc/scripts/desktop_mode.sh" <<EOS
#!/usr/bin/env bash
F="\$HOME/.i3rc/90-tiling-mode.local"
L="\$HOME/.i3rc/85-layer-mode.local"
case "\$1" in
    status) if [ -e "\$L" ]; then echo layers; elif [ -e "\$F" ]; then echo tiling; else echo floating; fi; exit 0 ;;
esac
echo "desktop_mode \$1" >> "$FAKE_LOG"
${1:-$body}
EOS
    chmod +x "$HOME/.i3rc/scripts/desktop_mode.sh"
}

@test "95-settings: BLE_I3_DESKTOP=tiling switches a floating desktop" {
    fake_desktop_mode
    run_settings BLE_I3_DESKTOP=tiling
    [ "$status" -eq 0 ]
    grep -qx 'desktop_mode tiling' "$FAKE_LOG"
    [ -e "$HOME/.i3rc/90-tiling-mode.local" ]
}

@test "95-settings: BLE_I3_DESKTOP=layers switches to the layer desktop" {
    fake_desktop_mode
    run_settings BLE_I3_DESKTOP=Layer
    [ "$status" -eq 0 ]
    grep -qx 'desktop_mode layers' "$FAKE_LOG"
    [ -e "$HOME/.i3rc/85-layer-mode.local" ]
    [[ "$output" == *"i3 desktop: layers."* ]]
}

@test "95-settings: BLE_I3_DESKTOP=floating leaves the layer desktop" {
    fake_desktop_mode
    touch "$HOME/.i3rc/85-layer-mode.local"
    run_settings BLE_I3_DESKTOP=floating
    [ "$status" -eq 0 ]
    grep -qx 'desktop_mode floating' "$FAKE_LOG"
    [ ! -e "$HOME/.i3rc/85-layer-mode.local" ]
}

@test "95-settings: BLE_I3_DESKTOP already in place switches nothing" {
    fake_desktop_mode
    touch "$HOME/.i3rc/90-tiling-mode.local"
    run_settings BLE_I3_DESKTOP=tiled
    [ "$status" -eq 0 ]
    ! grep -q 'desktop_mode' "$FAKE_LOG"
}

@test "95-settings: no BLE_I3_DESKTOP leaves the mode to the keybinding" {
    fake_desktop_mode
    touch "$HOME/.i3rc/90-tiling-mode.local"
    run_settings BLE_I3_BAR=all
    [ "$status" -eq 0 ]
    ! grep -q 'desktop_mode' "$FAKE_LOG"
    [ -e "$HOME/.i3rc/90-tiling-mode.local" ]
}

@test "95-settings: a BLE_I3_DESKTOP that is no mode is warned about and ignored" {
    fake_desktop_mode
    run_settings BLE_I3_DESKTOP=stacked
    [ "$status" -eq 0 ]
    [[ "$output" == *"not floating, tiling or layers"* ]]
    ! grep -q 'desktop_mode' "$FAKE_LOG"
}

@test "95-settings: with no i3 running the switch still counts once its flag is written" {
    # The real script writes its files, then dies at `i3-msg reload`.
    fake_desktop_mode 'rm -f "$HOME/.i3rc/90-tiling-mode.local"; exit 1'
    touch "$HOME/.i3rc/90-tiling-mode.local"
    run_settings BLE_I3_DESKTOP=floating
    [ "$status" -eq 0 ]
    [[ "$output" == *"i3 desktop: floating."* ]]
    [ ! -e "$HOME/.i3rc/90-tiling-mode.local" ]
}

@test "95-settings: b-apply re-applies settings, aliases and fonts, and replaces b-alias" {
    mkdir -p "$HOME/.bash"; touch "$HOME/.bash/bashrc"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    gen="$HOME/.bash/bash-ble.local"
    grep -q '^b-apply() {' "$gen"
    ! grep -q 'b-alias' "$gen"
    for m in 25-idle-poweroff 95-settings 99-font-sizes; do grep -q "basic/$m.sh" "$gen"; done
    bash -n "$gen"
}

# example LINES...  — the settings.local.example run_settings reads.
example() { printf '%s\n' "$@" > "$BATS_TEST_TMPDIR/settings.local.example"; }

@test "95-settings: a key new in the example is added to settings.local, with its comments" {
    example '# ── The i3 desktop' '# How i3 lays out windows.' 'BLE_I3_DESKTOP=floating' '' \
            '# The browsers.' 'BLE_BROWSER_CLEAN_DAYS=7'
    run_settings BLE_BROWSER_CLEAN_DAYS=31
    [ "$status" -eq 0 ]
    f="$BATS_TEST_TMPDIR/settings.local"
    grep -qx '# How i3 lays out windows.' "$f"
    grep -qx 'BLE_I3_DESKTOP=floating' "$f"
    [ "$(grep -c '^BLE_BROWSER_CLEAN_DAYS=' "$f")" -eq 1 ]
    grep -qx 'BLE_BROWSER_CLEAN_DAYS=31' "$f"
}

@test "95-settings: a paragraph with two keys adds only the missing one" {
    example '# Two keys.' 'BLE_I3_TITLEBAR=false' 'BLE_I3_BAR=all'
    run_settings BLE_I3_TITLEBAR=true
    [ "$status" -eq 0 ]
    f="$BATS_TEST_TMPDIR/settings.local"
    grep -qx 'BLE_I3_BAR=all' "$f"
    [ "$(grep -c '^BLE_I3_TITLEBAR=' "$f")" -eq 1 ]
}

@test "95-settings: a key you commented out is not added back" {
    example 'BLE_I3_DESKTOP=floating'
    run_settings '#BLE_I3_DESKTOP=tiling'
    [ "$status" -eq 0 ]
    ! grep -q '^BLE_I3_DESKTOP' "$BATS_TEST_TMPDIR/settings.local"
}

@test "95-settings: keys commented out in the example are never added" {
    example '#BLE_GIT_NAME=Your Name'
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    ! grep -q 'BLE_GIT_NAME' "$BATS_TEST_TMPDIR/settings.local"
}

@test "95-settings: a second run adds nothing more" {
    example '# The browsers.' 'BLE_BROWSER_CLEAN_DAYS=7' '' 'BLE_I3_BAR=all'
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    f="$BATS_TEST_TMPDIR/settings.local"
    cp "$f" "$BATS_TEST_TMPDIR/after-first"
    BLE_SETTINGS_LOCAL="$f" BLE_ALIASES_LOCAL="$BATS_TEST_TMPDIR/aliases.local" \
    BLE_SETTINGS_EXAMPLE="$BATS_TEST_TMPDIR/settings.local.example" \
        run bash "$REPO/basic/95-settings.sh" </dev/null
    [ "$status" -eq 0 ]
    cmp "$f" "$BATS_TEST_TMPDIR/after-first"
}

@test "95-settings: --dry-run only says what it would add" {
    example 'BLE_I3_BAR=all'
    printf 'BLE_BROWSER_CLEAN_DAYS=7\n' > "$BATS_TEST_TMPDIR/settings.local"
    mkdir -p "$HOME/.i3rc"; echo 'include ~/.i3rc/*.local' > "$HOME/.i3rc/config"
    DRY_RUN=true BLE_SETTINGS_LOCAL="$BATS_TEST_TMPDIR/settings.local" \
    BLE_ALIASES_LOCAL="$BATS_TEST_TMPDIR/aliases.local" \
    BLE_SETTINGS_EXAMPLE="$BATS_TEST_TMPDIR/settings.local.example" \
        run bash "$REPO/basic/95-settings.sh" </dev/null
    [[ "$output" == *"would add:"*"BLE_I3_BAR"* ]]
    ! grep -q 'BLE_I3_BAR' "$BATS_TEST_TMPDIR/settings.local"
}

# alacritty_repo  — a ~/.alacritty whose alacritty.toml imports opacity.local.toml.
alacritty_repo() {
    mkdir -p "$HOME/.alacritty"
    printf 'import = ["~/.alacritty/opacity.local.toml"]\n' > "$HOME/.alacritty/alacritty.toml"
}

@test "95-settings: BLE_TERMINAL_OPACITY lands in ~/.alacritty/opacity.local.toml" {
    alacritty_repo
    run_settings BLE_TERMINAL_OPACITY=0.85
    [ "$status" -eq 0 ]
    grep -qx 'opacity = 0.85' "$HOME/.alacritty/opacity.local.toml"
}

@test "95-settings: no BLE_TERMINAL_OPACITY drops the file, so the theme decides" {
    alacritty_repo
    echo 'opacity = 0.5' > "$HOME/.alacritty/opacity.local.toml"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.alacritty/opacity.local.toml" ]
}

@test "95-settings: a BLE_TERMINAL_OPACITY that is not 0 to 1 is warned about and ignored" {
    alacritty_repo
    run_settings BLE_TERMINAL_OPACITY=85
    [ "$status" -eq 0 ]
    [[ "$output" == *"not a number from 0 to 1"* ]]
    [ ! -e "$HOME/.alacritty/opacity.local.toml" ]
}

@test "95-settings: an alacritty.toml without the import gets a warning, not a file" {
    mkdir -p "$HOME/.alacritty"; echo '[font]' > "$HOME/.alacritty/alacritty.toml"
    run_settings BLE_TERMINAL_OPACITY=0.9
    [ "$status" -eq 0 ]
    [[ "$output" == *"does not load opacity.local.toml"* ]]
    [ ! -e "$HOME/.alacritty/opacity.local.toml" ]
}

# eww_repo  — a ~/.i3rc/eww whose eww.scss imports color.local.scss and focus.local.scss.
eww_repo() {
    mkdir -p "$HOME/.i3rc/eww"
    printf '@import "color.local.scss";\n@import "focus.local.scss";\n' > "$HOME/.i3rc/eww/eww.scss"
}

@test "95-settings: BLE_BAR_COLOR is gone: warned about, and the old file is dropped" {
    mkdir -p "$HOME/.i3rc/eww"
    printf '@import "focus.local.scss";\n' > "$HOME/.i3rc/eww/eww.scss"
    echo '.bar { background: red; }' > "$HOME/.i3rc/eww/color.local.scss"
    run_settings BLE_BAR_COLOR=wallpaper
    [ "$status" -eq 0 ]
    [[ "$output" == *"'BLE_BAR_COLOR' is no longer read"* ]]
    [ ! -e "$HOME/.i3rc/eww/color.local.scss" ]
}

@test "95-settings: an older eww.scss that still imports color.local.scss keeps the file" {
    eww_repo
    echo '// old' > "$HOME/.i3rc/eww/color.local.scss"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    [ -e "$HOME/.i3rc/eww/color.local.scss" ]
}

# bar_text_repo  — a ~/.i3rc/eww whose eww.yuck reads bar-text.local.
bar_text_repo() {
    mkdir -p "$HOME/.i3rc/eww"
    echo '(defpoll bartext "head -n1 ~/.i3rc/eww/bar-text.local")' > "$HOME/.i3rc/eww/eww.yuck"
}

@test "95-settings: BLE_BAR_TEXT lands in bar-text.local, a quoted '#' kept" {
    bar_text_repo
    run_settings 'BLE_BAR_TEXT="ciao #1 mondo"'
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.i3rc/eww/bar-text.local")" = "ciao #1 mondo" ]
}

@test "95-settings: an empty BLE_BAR_TEXT drops bar-text.local, so the bar shows nothing" {
    bar_text_repo
    echo old > "$HOME/.i3rc/eww/bar-text.local"
    run_settings BLE_BAR_TEXT=
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.i3rc/eww/bar-text.local" ]
}

@test "95-settings: an eww.yuck that does not read bar-text.local gets a warning, not a file" {
    mkdir -p "$HOME/.i3rc/eww"
    echo '(defwidget bar [])' > "$HOME/.i3rc/eww/eww.yuck"
    run_settings 'BLE_BAR_TEXT=hello'
    [ "$status" -eq 0 ]
    [[ "$output" == *"does not load bar-text.local"* ]]
    [ ! -e "$HOME/.i3rc/eww/bar-text.local" ]
}

@test "95-settings: the bar's current workspace takes i3's focused colour" {
    eww_repo
    run_settings 'BLE_PRIMARY_COLOR=#0F3D7C' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx '.ws.focused { background: #0f3d7c; color: #ffffff; }' "$HOME/.i3rc/eww/focus.local.scss"
}

# Ultramarines: blue and gold. The chip is always the primary colour and all
# its text the secondary one, even when they read poorly on each other.
@test "95-settings: the bar's chip takes the primary colour, all its text the secondary one" {
    eww_repo
    run_settings 'BLE_PRIMARY_COLOR=#0D407F' 'BLE_SECONDARY_COLOR=#C39E45'
    [ "$status" -eq 0 ]
    grep -qx '.chip.first { background: #0d407f; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.chip.second { background: #0d407f; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.wincount .vis { color: #c39e45; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.wincount .all { color: #c39e45; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.chip.second .sep { color: #c39e45; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.bartext { color: #c39e45; }' "$HOME/.i3rc/eww/focus.local.scss"
    # A monitor without the focus: the same two colours, swapped.
    grep -qx '.unfocused .chip.first, .unfocused .chip.second { background: #c39e45; }' "$HOME/.i3rc/eww/focus.local.scss"
    grep -qx '.unfocused .chip label, .unfocused .chip.second .sep { color: #0d407f; }' "$HOME/.i3rc/eww/focus.local.scss"
}

@test "95-settings: the bar's volume fill takes the focused colour" {
    eww_repo
    run_settings 'BLE_PRIMARY_COLOR=#0F3D7C'
    [ "$status" -eq 0 ]
    grep -qx '.volbar highlight { background-color: #0f3d7c; }' "$HOME/.i3rc/eww/focus.local.scss"
}

@test "95-settings: the media progress bar takes the focused colour" {
    eww_repo
    run_settings 'BLE_PRIMARY_COLOR=#0F3D7C'
    [ "$status" -eq 0 ]
    grep -qx '.pbar progress { background-color: #0f3d7c; }' "$HOME/.i3rc/eww/focus.local.scss"
}

@test "95-settings: a new focused colour reloads the running bar, the same one does not" {
    eww_repo
    export DISPLAY=:0
    fake_cmd eww 'echo "eww $*" >> "$FAKE_LOG"'
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    grep -qx "eww -c $HOME/.i3rc/eww reload" "$FAKE_LOG"
    : > "$FAKE_LOG"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    ! grep -q '^eww' "$FAKE_LOG"
}

@test "95-settings: an i3 repo with no focus.local.scss import gets no file, only a warning" {
    mkdir -p "$HOME/.i3rc/eww"
    printf '@import "color.local.scss";\n' > "$HOME/.i3rc/eww/eww.scss"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    [[ "$output" == *"does not load focus.local.scss"* ]]
    [ ! -e "$HOME/.i3rc/eww/focus.local.scss" ]
}

@test "95-settings: rofi takes the focused colour for the picked row and the unfocused one for the prompt" {
    mkdir -p "$HOME/.i3rc/rofi"
    echo '@import "~/.i3rc/rofi/focus.local.rasi"' > "$HOME/.i3rc/rofi/launcher.rasi"
    run_settings 'BLE_PRIMARY_COLOR=#0F3D7C' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx '\* { accent: #0f3d7c; on-accent: #ffffff; second: #d7af00; on-second: #1d2021; }' \
        "$HOME/.i3rc/rofi/focus.local.rasi"
}

@test "95-settings: GTK menus hover in the focused colour, where gtk.css imports it" {
    mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"
    echo '@import url("focus.local.css");' > "$HOME/.config/gtk-3.0/gtk.css"
    echo '@import url("size.local.css");' > "$HOME/.config/gtk-4.0/gtk.css"
    run_settings 'BLE_PRIMARY_COLOR=#0F3D7C' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx '@define-color cat_accent    #0f3d7c;' "$HOME/.config/gtk-3.0/focus.local.css"
    [[ "$output" == *"gtk-4.0/gtk.css does not load focus.local.css"* ]]
    [ ! -e "$HOME/.config/gtk-4.0/focus.local.css" ]
}

@test "95-settings: dunst frames take the i3 colours, and a running dunst reloads only on a change" {
    mkdir -p "$HOME/.config/dunst"; : > "$HOME/.config/dunst/dunstrc"
    fake_cmd pgrep 'exit 0'
    fake_cmd dunstctl 'echo "dunstctl $*" >> "$FAKE_LOG"'
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    f="$HOME/.config/dunst/dunstrc.d/50-focus.local.conf"
    [ "$(grep -c 'frame_color = "#8700d7"' "$f")" -eq 2 ]
    grep -q 'frame_color = "#005f00"' "$f"
    grep -qx 'dunstctl reload' "$FAKE_LOG"
    : > "$FAKE_LOG"
    run_settings BLE_PRIMARY_COLOR=92 BLE_SECONDARY_COLOR=22
    [ "$status" -eq 0 ]
    ! grep -q '^dunstctl' "$FAKE_LOG"
}

# fake_xinput  — one touchpad (id 11) and one mouse (id 12); set-prop is logged.
fake_xinput() {
    export BLE_XORG_CONF_DIR="$BATS_TEST_TMPDIR/xorg.conf.d" DISPLAY=:0 BLE_PROFILE=desktop
    fake_cmd xinput 'case "$1" in
        list) printf "11\n12\n" ;;
        list-props) [ "$2" = 11 ] && echo "libinput Tapping Enabled (300): 1"; echo "libinput Accel Speed (301): 0.0" ;;
        set-prop) echo "xinput $*" >> "$FAKE_LOG" ;;
    esac'
}

@test "95-settings: BLE_TRACKPAD_SPEED lands in xorg.conf.d and on the touchpad now" {
    fake_xinput
    run_settings BLE_TRACKPAD_SPEED=0.4
    [ "$status" -eq 0 ]
    grep -q 'Option          "AccelSpeed" "0.4"' "$BLE_XORG_CONF_DIR/60-ble-trackpad-speed.conf"
    grep -qx 'xinput set-prop 11 libinput Accel Speed 0.4' "$FAKE_LOG"
    ! grep -q 'set-prop 12' "$FAKE_LOG"
}

@test "95-settings: the same BLE_TRACKPAD_SPEED again does not touch the root file" {
    fake_xinput
    run_settings BLE_TRACKPAD_SPEED=-0.5
    : > "$FAKE_LOG"
    run_settings BLE_TRACKPAD_SPEED=-0.5
    [ "$status" -eq 0 ]
    [[ "$output" == *"Trackpad speed already -0.5"* ]]
    ! grep -q '^sudo install' "$FAKE_LOG"
}

@test "95-settings: no BLE_TRACKPAD_SPEED drops the file and puts the default back" {
    fake_xinput
    run_settings BLE_TRACKPAD_SPEED=1
    : > "$FAKE_LOG"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    [ ! -e "$BLE_XORG_CONF_DIR/60-ble-trackpad-speed.conf" ]
    grep -qx 'xinput set-prop 11 libinput Accel Speed 0' "$FAKE_LOG"
}

@test "95-settings: a BLE_TRACKPAD_SPEED that is not -1 to 1 is warned about and ignored" {
    fake_xinput
    run_settings BLE_TRACKPAD_SPEED=5
    [ "$status" -eq 0 ]
    [[ "$output" == *"not a number from -1 to 1"* ]]
    [ ! -e "$BLE_XORG_CONF_DIR/60-ble-trackpad-speed.conf" ]
    ! grep -q 'set-prop' "$FAKE_LOG"
}

@test "95-settings: a desktop without xinput gets it installed" {
    export BLE_XORG_CONF_DIR="$BATS_TEST_TMPDIR/xorg.conf.d" BLE_PROFILE=desktop
    run_settings BLE_TRACKPAD_SPEED=0.2
    [ "$status" -eq 0 ]
    grep -q 'apt-get install -y xinput' "$FAKE_LOG"
}

@test "95-settings: a server sets no trackpad speed and installs nothing for it" {
    export BLE_XORG_CONF_DIR="$BATS_TEST_TMPDIR/xorg.conf.d" BLE_PROFILE=server
    run_settings BLE_TRACKPAD_SPEED=0.2
    [ "$status" -eq 0 ]
    [ ! -e "$BLE_XORG_CONF_DIR/60-ble-trackpad-speed.conf" ]
    ! grep -q 'xinput' "$FAKE_LOG"
}

@test "95-settings: bash loads the tracked aliases file, then aliases.local" {
    mkdir -p "$HOME/.bash"; touch "$HOME/.bash/bashrc"
    echo "alias ll='ls -l'" > "$BATS_TEST_TMPDIR/aliases.local"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    gen="$HOME/.bash/bash-ble.local"
    shared="$(grep -n "\. $REPO/aliases\$" "$gen" | cut -d: -f1)"
    mine="$(grep -nx "alias ll='ls -l'" "$gen" | cut -d: -f1)"
    [ -n "$shared" ] && [ -n "$mine" ] && [ "$shared" -lt "$mine" ]
}

@test "aliases: b-temp, fn and home are in the tracked file, and it parses" {
    for a in b-temp fn home calc v ta lz ld gs gp; do grep -q "^alias $a=" "$REPO/aliases"; done
    bash -n "$REPO/aliases"
}

@test "aliases: b-setup runs setup.sh from the repo, with the given arguments" {
    mkdir -p "$BATS_TEST_TMPDIR/ble"
    printf '#!/bin/bash\necho "ran in $PWD with $*"\n' > "$BATS_TEST_TMPDIR/ble/setup.sh"
    run bash -c "source '$REPO/aliases'; cd /; BLE_HOME='$BATS_TEST_TMPDIR/ble' b-setup --foo; echo \"after: \$PWD\""
    [ "$status" -eq 0 ]
    [[ "$output" == *"ran in $BATS_TEST_TMPDIR/ble with --foo"* ]]
    [[ "$output" == *"after: /"* ]]
}

@test "95-settings: the editor is always vim, and BLE_EDITOR is no longer read" {
    mkdir -p "$HOME/.bash"; touch "$HOME/.bash/bashrc"
    run_settings BLE_EDITOR=nano
    [ "$status" -eq 0 ]
    [[ "$output" == *"'BLE_EDITOR' is no longer read"* ]]
    grep -qx 'export EDITOR=vim' "$HOME/.bash/bash-ble.local"
    grep -qx 'export VISUAL=vim' "$HOME/.bash/bash-ble.local"
}

@test "95-settings: ~/.bashrc says where aliases go, once" {
    mkdir -p "$HOME/.bash"; touch "$HOME/.bash/bashrc" "$HOME/.bashrc"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$(grep -c 'best-linux-environment: aliases go in' "$HOME/.bashrc")" -eq 1 ]
}

@test "95-settings: a missing aliases.local is created empty" {
    rm -f "$BATS_TEST_TMPDIR/aliases.local"
    run_settings BLE_BROWSER_CLEAN_DAYS=7
    [ "$status" -eq 0 ]
    [ -f "$BATS_TEST_TMPDIR/aliases.local" ] && [ ! -s "$BATS_TEST_TMPDIR/aliases.local" ]
}

# ── the other apps: primary for the important thing, secondary for the rest ──
# #0f3d7c is dark (white text, nearest 256: 24); 178 is #d7af00, light (text 1d2021).

@test "95-settings: vim's selection and current match are focused, other matches unfocused" {
    mkdir -p "$HOME/.vim/config_files"
    echo 'autocmd ColorScheme * silent! source ~/.vim/focus.local.vim' > "$HOME/.vim/config_files/colorscheme.vim"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.vim/focus.local.vim"
    grep -qx 'highlight Visual    guibg=#0f3d7c guifg=#ffffff gui=NONE ctermbg=24 ctermfg=231 cterm=NONE' "$f"
    grep -q '^highlight IncSearch guibg=#0f3d7c ' "$f"
    grep -q '^highlight Search    guibg=#d7af00 guifg=#1d2021 .*ctermbg=178 ' "$f"
}

@test "95-settings: no vim colour file while colorscheme.vim does not source it" {
    mkdir -p "$HOME/.vim/config_files"
    echo '" nothing' > "$HOME/.vim/config_files/colorscheme.vim"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.vim/focus.local.vim" ]
    [[ "$output" == *"does not load focus.local.vim"* ]]
}

@test "95-settings: Firefox selects in the focused colour, highlights all in the unfocused one" {
    mkdir -p "$HOME/.firefox"
    echo 'cat user.settings.local.js' > "$HOME/.firefox/install.sh"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.firefox/user.settings.local.js"
    grep -qx 'user_pref("ui.highlight", "#0f3d7c");' "$f"
    grep -qx 'user_pref("ui.highlighttext", "#ffffff");' "$f"
    # The current match one step off the selection, or Firefox inverts it.
    grep -qx 'user_pref("ui.textSelectAttentionBackground", "#0f3d7b");' "$f"
    grep -qx 'user_pref("ui.textHighlightBackground", "#d7af00");' "$f"
}

@test "95-settings: BLE_FIREFOX_TITLEBAR is gone: warned about, and no pref written" {
    mkdir -p "$HOME/.firefox"
    echo 'cat user.settings.local.js' > "$HOME/.firefox/install.sh"
    run_settings BLE_FIREFOX_TITLEBAR=false BLE_FIREFOX_TOOLBAR=true
    [ "$status" -eq 0 ]
    [[ "$output" == *"'BLE_FIREFOX_TITLEBAR' is no longer read"* ]]
    ! grep -q 'inTitlebar' "$HOME/.firefox/user.settings.local.js"
}

@test "95-settings: BLE_FIREFOX_TOOLBAR starts Firefox with the top bar shown or folded" {
    mkdir -p "$HOME/.firefox"
    echo 'cat user.settings.local.js' > "$HOME/.firefox/install.sh"
    f="$HOME/.firefox/user.settings.local.js"
    run_settings BLE_FIREFOX_TOOLBAR=true
    [ "$status" -eq 0 ]
    grep -qx 'user_pref("browser.toolbars.bookmarks.visibility", "always");' "$f"
    run_settings BLE_FIREFOX_TOOLBAR=no
    [ "$status" -eq 0 ]
    grep -qx 'user_pref("browser.toolbars.bookmarks.visibility", "never");' "$f"
}

@test "95-settings: Firefox's selected tab takes the focused colour, and follows a change" {
    mkdir -p "$HOME/.firefox/chrome"
    echo 'cat user.settings.local.js' > "$HOME/.firefox/install.sh"
    echo '@import url("userChrome.settings.local.css");' > "$HOME/.firefox/chrome/userChrome.css"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.firefox/chrome/userChrome.settings.local.css"
    grep -qx ':root { --ble-focus-color: #0f3d7c; --ble-focus-text: #ffffff; }' "$f"
    run_settings 'BLE_PRIMARY_COLOR=#fdb825' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    grep -qx ':root { --ble-focus-color: #fdb825; --ble-focus-text: #1d2021; }' "$f"
}

@test "95-settings: a userChrome.css without the hook gets no colour file, and says so" {
    mkdir -p "$HOME/.firefox/chrome"
    echo 'cat user.settings.local.js' > "$HOME/.firefox/install.sh"
    echo ':root{}' > "$HOME/.firefox/chrome/userChrome.css"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.firefox/chrome/userChrome.settings.local.css" ]
    [[ "$output" == *"does not load userChrome.settings.local.css"* ]]
}

@test "95-settings: GTK selections focused, a hovered row unfocused, the GTK3 file dialog too" {
    mkdir -p "$HOME/.config/gtk-4.0"
    echo '@import url("focus.local.css");' > "$HOME/.config/gtk-4.0/gtk.css"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.config/gtk-4.0/focus.local.css"
    grep -qx '@define-color theme_selected_bg_color #0f3d7c;' "$f"
    grep -qx 'selection { background-color: #0f3d7c; color: #ffffff; }' "$f"
    grep -A1 -x 'treeview.view:selected,' "$f" | grep -qF '{ background-color: #0f3d7c; color: #ffffff; }'
    grep -qx 'treeview.view:hover:not(:selected) { background-color: #d7af00; color: #1d2021; }' "$f"
}

@test "95-settings: yazi's block is added once, replaced on a change, and the rest kept" {
    mkdir -p "$HOME/.config/yazi"
    printf '[flavor]\ndark = "gruvbox-dark"\n' > "$HOME/.config/yazi/theme.toml"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.config/yazi/theme.toml"
    grep -qx 'current = { fg = "#ffffff", bg = "#0f3d7c" }' "$f"
    grep -qx 'parent  = { fg = "#1d2021", bg = "#d7af00" }' "$f"
    grep -qx 'dark = "gruvbox-dark"' "$f"
    run_settings 'BLE_PRIMARY_COLOR=#7c0f3d' BLE_SECONDARY_COLOR=178
    [ "$(grep -c '^\[indicator\]' "$f")" -eq 1 ]
    grep -q 'bg = "#7c0f3d"' "$f"
    ! grep -q '0f3d7c' "$f"
    run_settings 'BLE_PRIMARY_COLOR=#7c0f3d' BLE_SECONDARY_COLOR=178
    [[ "$output" == *"colours already current"* ]]
}

@test "55-yazi: a rewrite of theme.toml keeps 95-settings' colour block" {
    ble '
        theme="$HOME/theme.toml"
        printf "[flavor]\ndark = \"x\"\n\n# >>> best-linux-environment: test\n[tabs]\n# <<< best-linux-environment\n" > "$theme"
        focus_block="$(sed -n "/^# >>> best-linux-environment/,/^# <<< best-linux-environment/p" "$theme")"
        BLE_FORCE=true config_write "$theme" --seed <<TOML
[flavor]
dark = "x"${focus_block:+

$focus_block}
TOML
        echo "written=$CONFIG_WRITTEN"'
    [ "$status" -eq 0 ]
    [[ "$output" == *"written=false"* ]]
    grep -qx '# >>> best-linux-environment: test' "$HOME/theme.toml"
}

@test "95-settings: fzf and lazygit get the colours from the shell file" {
    mkdir -p "$HOME/.bash"; touch "$HOME/.bash/bashrc"
    fake_cmd lazygit 'true'
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    gen="$HOME/.bash/bash-ble.local"
    grep -qF 'export FZF_DEFAULT_OPTS="--color=bg+:#0f3d7c,fg+:#ffffff,hl+:#ffffff,pointer:#0f3d7c,marker:#d7af00,hl:#d7af00,prompt:#d7af00,info:#d7af00"' "$gen"
    grep -qF 'export FZF_DEFAULT_OPTS="--color=bg+:24,fg+:231,' "$gen"
    grep -qF 'export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml,$HOME/.config/lazygit/focus.local.yml"' "$gen"
    grep -qx "      - '#0f3d7c'" "$HOME/.config/lazygit/focus.local.yml"
    grep -qx "      - '#d7af00'" "$HOME/.config/lazygit/focus.local.yml"
    [ -e "$HOME/.config/lazygit/config.yml" ]
}

@test "95-settings: ncmpcpp's bar takes both colours, only where the i3 repo left them out" {
    fake_cmd ncmpcpp 'true'
    mkdir -p "$HOME/.config/ncmpcpp"
    echo 'progressbar_color = "240"' > "$HOME/.config/ncmpcpp/config"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ ! -e "$HOME/.ncmpcpp/config" ]
    echo '# best-linux-environment writes them' > "$HOME/.config/ncmpcpp/config"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    # ncmpcpp counts colours from 1 (1 is the terminal's colour 0), so each is the 256-colour index + 1.
    grep -qx 'progressbar_elapsed_color = "25"' "$HOME/.ncmpcpp/config"
    grep -qx 'progressbar_color         = "179"' "$HOME/.ncmpcpp/config"
}

@test "95-settings: Flameshot's two colour keys change, the rest of its ini stays" {
    fake_cmd flameshot 'true'
    mkdir -p "$HOME/.config/flameshot"
    printf '[General]\nsavePath=/tmp/x\nuiColor=#740096\n' > "$HOME/.config/flameshot/flameshot.ini"
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    f="$HOME/.config/flameshot/flameshot.ini"
    grep -qx 'savePath=/tmp/x' "$f"
    grep -qx 'uiColor=#0f3d7c' "$f"
    grep -qx 'contrastUiColor=#d7af00' "$f"
    [ "$(grep -c '^uiColor=' "$f")" -eq 1 ]
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [[ "$output" == *"Flameshot colours already current"* ]]
}

@test "95-settings: the lock screen gets the focused colour, a server does not" {
    run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.config/b-lock/focus.local")" = "0f3d7c" ]
    rm -rf "$HOME/.config/b-lock"
    BLE_PROFILE=server run_settings 'BLE_PRIMARY_COLOR=#0f3d7c' BLE_SECONDARY_COLOR=178
    [ ! -e "$HOME/.config/b-lock/focus.local" ]
}

@test "95-settings: Vimium C's hints and find take the primary colour, in every browser repo that reads the file" {
    mkdir -p "$HOME/.firefox" "$HOME/.brave"
    echo 'cat user.settings.local.js vimium-c-colors.local.css' > "$HOME/.firefox/install.sh"
    echo 'node sync "$REPO/vimium-c-colors.local.css"' > "$HOME/.brave/launch.sh"
    run_settings 'BLE_PRIMARY_COLOR=#fdb825' 'BLE_SECONDARY_COLOR=#9a1115'
    [ "$status" -eq 0 ] || { echo "$output"; false; }
    for f in "$HOME/.firefox/vimium-c-colors.local.css" "$HOME/.brave/vimium-c-colors.local.css"; do
        grep -qF '.LH, .D>.LH, .HM>.LH { background: #fdb825 !important; border-color: #fdb825 !important; color: #1d2021 !important; }' "$f"
        # The section marker Vimium C splits its CSS on, alone at the start of a line.
        grep -qx '/\* #find:selection \*/' "$f"
        grep -qF '::selection { background: #fdb825 !important; color: #1d2021 !important; }' "$f"
        # Firefox stores a non-Latin-1 string differently: keep the file ASCII.
        ! LC_ALL=C grep -q '[^ -~]' "$f"
    done
}

@test "95-settings: a browser repo whose installer does not read Vimium C's colours gets no file, only a warning" {
    mkdir -p "$HOME/.chrome"
    echo 'node sync' > "$HOME/.chrome/launch.sh"
    run_settings 'BLE_PRIMARY_COLOR=#fdb825' 'BLE_SECONDARY_COLOR=#9a1115'
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/.chrome/vimium-c-colors.local.css" ]
    [[ "$output" == *"does not load vimium-c-colors.local.css"* ]]
}

#!/usr/bin/env bats
# basic/55-yazi.sh — the picture previews: images, PDF, video and fonts go through
# the remote-preview plugin, which shows file info over SSH or with no desktop.

load helpers

RULE='run  = "remote-preview"'

# bats runs one setup(): keep the shared one under another name and call it.
eval "$(declare -f setup | sed '1s/^setup/helpers_setup/')"
setup() {
    helpers_setup
    YAZI_DIR="$HOME/.config/yazi"
    YAZI_TOML="$YAZI_DIR/yazi.toml"
    PLUGIN="$YAZI_DIR/plugins/remote-preview.yazi/main.lua"
    # Everything the module would download is already here, so nothing is fetched.
    mkdir -p "$HOME/.local/bin" "$YAZI_DIR/flavors/gruvbox-dark.yazi" "$YAZI_DIR/plugins/git.yazi"
    for b in yazi ya fzf; do
        printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/.local/bin/$b"
        chmod +x "$HOME/.local/bin/$b"
    done
    fake_cmd ueberzugpp 'exit 0'
}

@test "55-yazi: a fresh setup routes picture previews through remote-preview" {
    run bash "$REPO/basic/55-yazi.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -q 'SSH_CONNECTION' "$PLUGIN"
    grep -q 'WAYLAND_DISPLAY' "$PLUGIN"
    # Over SSH a PDF shows its first page as text, under a timeout.
    grep -q '"timeout"' "$PLUGIN"
    grep -q '"pdftotext", "-f", "1", "-l", "1"' "$PLUGIN"
    [ "$(grep -cF "$RULE" "$YAZI_TOML")" -eq 2 ]
    grep -qF 'mime = "{image,video,font}/*"' "$YAZI_TOML"
    grep -qF 'mime = "application/{pdf,ms-opentype}"' "$YAZI_TOML"
    # The git fetchers written earlier in the module are still there.
    grep -q 'group = "git"' "$YAZI_TOML"
}

@test "55-yazi: a second run adds the previewers only once" {
    bash "$REPO/basic/55-yazi.sh" </dev/null
    run bash "$REPO/basic/55-yazi.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"already routes picture previews"* ]]
    [ "$(grep -cF "$RULE" "$YAZI_TOML")" -eq 2 ]
}

@test "55-yazi: an inline prepend_previewers list is left alone" {
    mkdir -p "$YAZI_DIR"
    printf '%s\n' '[plugin]' 'prepend_previewers = [' \
        $'\t{ mime = "text/*", run = "code" },' ']' > "$YAZI_TOML"
    run bash "$REPO/basic/55-yazi.sh" </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"its own prepend_previewers"* ]]
    ! grep -qF "$RULE" "$YAZI_TOML"
    grep -qF 'run = "code"' "$YAZI_TOML"
}

@test "55-yazi: adding the git fetchers keeps the rest of yazi.toml" {
    mkdir -p "$YAZI_DIR"
    printf '%s\n' '[opener]' 'pdf = [' \
        $'\t{ run = \'okular -- %s\', orphan = true, desc = "Okular", for = "unix" },' ']' > "$YAZI_TOML"
    run bash "$REPO/basic/55-yazi.sh" </dev/null
    [ "$status" -eq 0 ]
    grep -qF "okular -- %s" "$YAZI_TOML"
    grep -q 'group = "git"' "$YAZI_TOML"
}

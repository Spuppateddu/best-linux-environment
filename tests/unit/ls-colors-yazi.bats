#!/usr/bin/env bats
# lib/ls-colors-yazi.sh — LS_COLORS turned into yazi [filetype] rules.

load helpers

setup() {
    # shellcheck source=/dev/null
    source "$REPO/lib/ls-colors-yazi.sh"
}

@test "ls-colors-yazi: file types come first, in the order ls decides" {
    run ls_colors_to_yazi <<<'di=01;34:ln=01;36:or=40;31;01:ex=01;32:*.tar=01;31'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "[filetype]" ]
    [ "${lines[2]}" = '  { url = "*", is = "orphan", fg = "red", bg = "black", bold = true },' ]
    [ "${lines[3]}" = '  { url = "*", is = "link", fg = "cyan", bold = true },' ]
    [ "${lines[4]}" = '  { url = "*/", fg = "blue", bold = true },' ]
    [ "${lines[5]}" = '  { url = "*", is = "exec", fg = "green", bold = true },' ]
    [ "${lines[6]}" = '  { url = "*.tar", fg = "red", bold = true },' ]
    [ "${lines[7]}" = "]" ]
}

@test "ls-colors-yazi: extensions with the same colour share one rule" {
    run ls_colors_to_yazi <<<'*.zip=01;31:*.jpg=01;35:*.tar=01;31:*~=00;90'
    [[ "$output" == *'{ url = "*{.zip,.tar}", fg = "red", bold = true },'* ]]
    [[ "$output" == *'{ url = "*.jpg", fg = "magenta", bold = true },'* ]]
    [[ "$output" == *'{ url = "*~", fg = "darkgray" },'* ]]
}

@test "ls-colors-yazi: 256 and true colours become hex, slots 0-15 stay names" {
    run ls_colors_to_yazi <<<'*.a=38;5;208:*.b=38;5;12:*.c=38;2;1;2;3;48;5;4'
    [[ "$output" == *'{ url = "*.a", fg = "#ff8700" },'* ]]
    [[ "$output" == *'{ url = "*.b", fg = "lightblue" },'* ]]
    [[ "$output" == *'{ url = "*.c", fg = "#010203", bg = "blue" },'* ]]
}

@test "ls-colors-yazi: ln=target and plain 00 entries make no rule" {
    run ls_colors_to_yazi <<<'ln=target:fi=00:rs=0'
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 3 ]
}

@test "ls-colors-yazi: the default dircolors list gives a valid rule per entry kind" {
    command -v dircolors >/dev/null || skip "no dircolors"
    lsc="$(dircolors -b | sed -n "s/^LS_COLORS='\(.*\)';\$/\1/p")"
    run ls_colors_to_yazi <<<"$lsc"
    [ "$status" -eq 0 ]
    [[ "$output" == *'{ url = "*/", fg = "blue", bold = true },'* ]]
    [[ "$output" == *'.jpg,'* ]]
}

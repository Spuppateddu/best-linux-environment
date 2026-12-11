#!/usr/bin/env bash
# settings.local + aliases.local into one override file per surface — the file
# each config reads LAST, so the config repos keep their own defaults and stay
# clean. Same shape as basic/99-font-sizes.sh. See README § settings.local.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

title "Settings (settings.local)"
# After the title, so what settings.local says about a typo of yours reads as
# part of this section rather than as a stray line above it.
source "$BLE_ROOT/lib/settings.sh"

# Belt and braces: basic/05-defaults.sh seeds these in a normal run, but this
# script is also reachable on its own, and it cannot write a colour back into a
# file that is not there.
settings_seed

if [[ -r "$BLE_SETTINGS_LOCAL" ]]; then
    step "Reading ${BLE_SETTINGS_LOCAL/#$HOME/\~}"
else
    skip "No settings.local — every surface keeps what its own repo ships."
fi

# hooked FILE NEEDLE  — true when the config repo's own file still names the
# override we are about to write. Warned about rather than fixed: that file
# belongs to the other repo, and one owner per file is why any of this works.
hooked() {
    [[ -f "$1" ]] || return 1
    grep -Fq "$2" "$1" && return 0
    warn "${1/#$HOME/\~} does not load $2 — pull that repo, the hook lives there."
    return 1
}

# ── 1. the colours, rolled once ──────────────────────────────────────────────
# Rolled here rather than in the parser, because rolling means WRITING: every
# colour goes back into settings.local, and a colour that changed on you at
# every boot would be a bug rather than a feature.
#
# "Roll again" from ./setup.sh: every colour goes, pinned ones too. Under
# --dry-run only the values are forgotten, so the preview shows the roll.
if [[ "${BLE_ROLL_COLORS:-false}" == true ]]; then
    if [[ "$DRY_RUN" == true ]]; then
        for k in "${BLE_COLOR_KEYS[@]}"; do printf -v "$k" '%s' ""; done
    else
        settings_forget_colors
    fi
    step "Rolling every colour again, as asked."
fi

# Which ones already had a value, taken BEFORE the roll: only a colour that was
# actually rolled is written back, so one you pinned by hand stays where you put
# it. Read after settings_load, so a value it threw out counts as missing.
declare -A HAD=()
for k in "${BLE_COLOR_KEYS[@]}"; do HAD[$k]="${!k}"; done

# The pair — never equal, never the same hue. Every surface's colour comes
# from these two (settings_derive_colors), so derive again after the roll.
roll_color_pair BLE_PRIMARY_COLOR BLE_SECONDARY_COLOR
settings_derive_colors

ROLLED=()
for k in "${BLE_COLOR_KEYS[@]}"; do
    [[ -z "${HAD[$k]}" ]] && ROLLED+=("$k")
done

if [[ ${#ROLLED[@]} -eq 0 ]]; then
    step "Colours: both are yours, from settings.local."
    for k in "${BLE_COLOR_KEYS[@]}"; do
        printf '%s    %s (%s) — %s%s\n' "$C_DIM" "${!k}" "$(color_name "${!k}")" "${BLE_COLOR_WHAT[$k]}" "$C_OFF"
    done
elif [[ "$DRY_RUN" == true ]]; then
    # Before the "no file" arm below: under --dry-run the seed above only
    # printed, so the file is missing for that reason and not for a real one.
    for k in "${ROLLED[@]}"; do
        printf '%s  would roll:%s %s=%s (%s) → %s\n' "$C_DIM" "$C_OFF" \
            "$k" "${!k}" "$(color_name "${!k}")" "${BLE_SETTINGS_LOCAL/#$HOME/\~}"
    done
elif [[ ! -f "$BLE_SETTINGS_LOCAL" ]]; then
    warn "No settings.local to write the rolled colours into — they change on the next run."
else
    # Appended rather than edited in place: the parser takes the LAST value of a
    # key, so the new line wins over a bad one above it without this having to
    # rewrite a file that is yours.
    {
        printf '\n# Rolled by best-linux-environment on %s, once. Delete a line below to get a\n' "$(date '+%F')"
        printf '# new one; edit it to keep the colour for good (0-255\n'
        printf '# or #rrggbb; the two must differ).\n'
        for k in "${ROLLED[@]}"; do
            printf '%s=%s   # %s — %s\n' "$k" "${!k}" "$(color_name "${!k}")" "${BLE_COLOR_WHAT[$k]}"
        done
    } >> "$BLE_SETTINGS_LOCAL"
    for k in "${ROLLED[@]}"; do
        ok "Rolled ${BLE_COLOR_WHAT[$k]}: $(color_name "${!k}")."
    done
    ok "Kept in ${BLE_SETTINGS_LOCAL/#$HOME/\~} — they will not change again."
fi

# Three spellings of each prompt colour, one per kind of terminal: exact
# (truecolor, which a #rrggbb needs), xterm-256, and the eight ANSI colours.
# For a number the exact one is the 256 one.
UT="$(color_sgr "$BLE_PROMPT_COLOR_USER")"; PT="$(color_sgr "$BLE_PROMPT_COLOR_PATH")"
UTZ="$BLE_PROMPT_COLOR_USER";              PTZ="$BLE_PROMPT_COLOR_PATH"
U256="$(color_to256 "$BLE_PROMPT_COLOR_USER")"; P256="$(color_to256 "$BLE_PROMPT_COLOR_PATH")"
# Computed once, unconditionally: section 4 wants it only when Alacritty is
# cloned, but the shell blocks below want it on every machine, headless ones
# included — that's what lets a machine's own colour ride an SSH session.
CURSOR_HEX="$(color_hex "$BLE_CURSOR_COLOR")"
U8="$(color_fallback8 "$U256")"; P8="$(color_fallback8 "$P256")"
UZ="$(color_zsh_name "$U8")";    PZ="$(color_zsh_name "$P8")"

# i3's two colours, in every spelling the surfaces below need. The rule they all
# follow: the PRIMARY one (focused) for the important thing — focus, the
# selection, the current match, the active row or tab; the SECONDARY one
# (unfocused) for the less important one — the other matches, a hover, the rest
# of a bar. Each comes with the text that reads on it (white or near-black).
# Empty when the key is (no roll on this path leaves it so, but a surface skips
# rather than writes "#" then).
F_HEX=""; F_TXT=""; F_256=""; F_TXT256=""
S_HEX=""; S_TXT=""; S_256=""; S_TXT256=""
if [[ -n "$BLE_I3_BORDER_COLOR" ]]; then
    F_HEX="$(color_hex "$BLE_I3_BORDER_COLOR")"; F_TXT="$(color_text_on "$BLE_I3_BORDER_COLOR")"
    F_256="$(color_to256 "$BLE_I3_BORDER_COLOR")"; F_TXT256="$(color_to256 "#$F_TXT")"
fi
if [[ -n "$BLE_I3_UNFOCUSED_COLOR" ]]; then
    S_HEX="$(color_hex "$BLE_I3_UNFOCUSED_COLOR")"; S_TXT="$(color_text_on "$BLE_I3_UNFOCUSED_COLOR")"
    S_256="$(color_to256 "$BLE_I3_UNFOCUSED_COLOR")"; S_TXT256="$(color_to256 "#$S_TXT")"
fi

# ── 2. the shared aliases ────────────────────────────────────────────────────
# Checked before it is copied anywhere: this file ends up sourced by every new
# shell, and a syntax error in it means no shell on this machine has a prompt.
ALIAS_BODY=""
for f in "$BLE_ALIASES_SHARED" "$BLE_ALIASES_LOCAL"; do
    [[ -s "$f" ]] || continue
    if ! bash -n "$f" 2>/dev/null; then
        fail "${f/#$HOME/\~} has a syntax error — not installing it."
        fail "Every new shell would break. What bash makes of it:"
        bash -n "$f" 2>&1 | sed 's/^/    /' >&2 || true
        FAILED_ALIASES=true
        continue
    fi
    step "Aliases: $(grep -cE '^[[:space:]]*(alias|[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\))' "$f" || true) definition(s) from ${f/#$HOME/\~}"
done
[[ "${FAILED_ALIASES:-false}" == true || ! -s "$BLE_ALIASES_LOCAL" ]] || \
    ALIAS_BODY="$(cat "$BLE_ALIASES_LOCAL")"

# ── 3. one override file per shell ───────────────────────────────────────────
# Loaded from ~/.<shell>rc, after the line the config repo put there — so this
# is the last word on the prompt, which is the only place it can be: bash sets
# PS1 at the very end of its own rc, and Oh My Zsh's theme sets PROMPT at the
# end of zsh's.
prompt_block_bash() {
    local b; b="$(cat <<'BASH_BLOCK'
# ── prompt ───────────────────────────────────────────────────────────────────
# Stock bash's `user@host:path$`, in the two colours settings.local rolled for
# this machine. \[ \] mark the escapes zero-width, else readline wraps long
# lines early.
if [[ $- == *i* ]]; then
    _ble_colors=$(tput colors 2>/dev/null || echo 0)
    # COLORTERM is how a terminal says it takes 24-bit colour; ssh does not pass
    # it on, so over ssh a #rrggbb falls back to its nearest 256 colour.
    if [[ "$COLORTERM" == truecolor || "$COLORTERM" == 24bit ]]; then
        PS1='${debian_chroot:+($debian_chroot)}\[\033[1;@UT@m\]\u@\h\[\033[00m\]:\[\033[1;@PT@m\]\w\[\033[00m\]\$ '
    elif [ "$_ble_colors" -ge 256 ]; then
        PS1='${debian_chroot:+($debian_chroot)}\[\033[1;38;5;@U256@m\]\u@\h\[\033[00m\]:\[\033[1;38;5;@P256@m\]\w\[\033[00m\]\$ '
    elif [ "$_ble_colors" -ge 8 ]; then
        # No 256-colour palette here: the nearest of the eight ANSI colours.
        PS1='${debian_chroot:+($debian_chroot)}\[\033[01;@U8@m\]\u@\h\[\033[00m\]:\[\033[01;@P8@m\]\w\[\033[00m\]\$ '
    else
        PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
    fi
    unset _ble_colors

    # The window title, which the assignment above dropped.
    case "$TERM" in
        xterm*|rxvt*|alacritty*|tmux*|screen*)
            PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
            ;;
    esac

    # OSC 12: paint the terminal cursor in THIS machine's colour for the length
    # of the SSH session, so you can tell which box you are on by the cursor
    # alone. OSC 112 on exit puts it back to the terminal's own default — which
    # is the local machine's colour, already painted by Alacritty's config —
    # so a box with no best-linux-environment never sends anything and the
    # cursor just stays whatever the local machine set. Nested SSH resets to
    # that same local default rather than the previous hop's colour.
    if [[ -n "$SSH_CLIENT" || -n "$SSH2_CLIENT" ]]; then
        case "$TERM" in
            xterm*|rxvt*|alacritty*|tmux*|screen*)
                printf '\e]12;#@CURSOR_HEX@\a'
                trap 'printf "\e]112\a"' EXIT
                ;;
        esac
    fi
fi
BASH_BLOCK
)"
    b="${b//@UT@/$UT}";     b="${b//@PT@/$PT}"
    b="${b//@U256@/$U256}"; b="${b//@P256@/$P256}"
    b="${b//@U8@/$U8}";     b="${b//@P8@/$P8}"
    b="${b//@CURSOR_HEX@/$CURSOR_HEX}"
    printf '%s\n' "$b"
}

prompt_block_zsh() {
    local b; b="$(cat <<'ZSH_BLOCK'
# ── prompt ───────────────────────────────────────────────────────────────────
# The gnzh prompt this repo's zsh config uses, rebuilt with the two colours
# settings.local rolled for this machine. Same shape, same git and virtualenv
# segments — only %n@%m and %~ change colour. In an anonymous function, the way
# gnzh does it, so none of the locals leak into your shell.
if [[ -o interactive ]]; then
  setopt prompt_subst
  zmodload -i zsh/terminfo 2>/dev/null
  () {
    local pr_user pr_op pr_host uc pc
    # COLORTERM: the terminal takes 24-bit colour, so a #rrggbb is exact.
    if [[ $COLORTERM == (truecolor|24bit) ]]; then
      uc='@UTZ@'; pc='@PTZ@'
    elif (( ${terminfo[colors]:-0} >= 256 )); then
      uc='@U256@'; pc='@P256@'
    else
      uc='@UZ@'; pc='@PZ@'
    fi

    # root stays red whatever the roll said: that one is a warning, not a style.
    if (( UID != 0 )); then
      pr_user="%F{$uc}%n%f"; pr_op='%f➤ %f'
    else
      pr_user='%F{red}%n%f'; pr_op='%F{red}➤ %f'
    fi
    # And so is "you are not on this machine".
    if [[ -n "$SSH_CLIENT" || -n "$SSH2_CLIENT" ]]; then
      pr_host='%F{red}%M%f'
    else
      pr_host="%F{$uc}%m%f"
    fi

    # Guarded: without Oh My Zsh these functions do not exist, and the prompt
    # would print a command-not-found line every time you press enter.
    local git_branch='' venv_prompt='' ruby_prompt=''
    (( ${+functions[git_prompt_info]} ))        && git_branch='$(git_prompt_info)'
    (( ${+functions[virtualenv_prompt_info]} )) && venv_prompt='$(virtualenv_prompt_info)'
    (( ${+functions[ruby_prompt_info]} ))       && ruby_prompt='$(ruby_prompt_info)'

    # Joined only when there is something to join, or an empty git segment
    # leaves two stray spaces hanging off the end of every prompt line.
    local head="╭─${venv_prompt}${pr_user}%F{cyan}@%f${pr_host} %B%F{$pc}%~%f%b"
    [[ -n "$ruby_prompt" ]] && head="$head ${ruby_prompt}"
    [[ -n "$git_branch" ]]  && head="$head ${git_branch}"

    PROMPT="$head
╰─${pr_op} "
    RPROMPT="%(?..%F{red}%? ↵%f)"
  }

  # OSC 12: paint the terminal cursor in THIS machine's colour for the length
  # of the SSH session, so you can tell which box you are on by the cursor
  # alone. OSC 112 on exit puts it back to the terminal's own default — which
  # is the local machine's colour, already painted by Alacritty's config —
  # so a box with no best-linux-environment never sends anything and the
  # cursor just stays whatever the local machine set. Nested SSH resets to
  # that same local default rather than the previous hop's colour.
  if [[ -n "$SSH_CLIENT" || -n "$SSH2_CLIENT" ]]; then
    case "$TERM" in
      xterm*|rxvt*|alacritty*|tmux*|screen*)
        printf '\e]12;#@CURSOR_HEX@\a'
        trap 'printf "\e]112\a"' EXIT
        ;;
    esac
  fi
fi
ZSH_BLOCK
)"
    b="${b//@UTZ@/$UTZ}";   b="${b//@PTZ@/$PTZ}"
    b="${b//@U256@/$U256}"; b="${b//@P256@/$P256}"
    b="${b//@UZ@/$UZ}";     b="${b//@PZ@/$PZ}"
    b="${b//@CURSOR_HEX@/$CURSOR_HEX}"
    printf '%s\n' "$b"
}

# shell_file SHELL  — the whole generated file for one shell, on stdout.
shell_file() {
    local shell_name="$1"
    printf '# Written by best-linux-environment — do NOT edit, every run rewrites it.\n'
    printf '# Change it in %s/settings.local and %s/aliases(.local) instead,\n' \
        "${BLE_ROOT/#$HOME/\~}" "${BLE_ROOT/#$HOME/\~}"
    printf '# then run ./setup.sh (or ./boot.sh, or just reboot).\n'
    printf '#\n'
    if [[ "$shell_name" == zsh ]]; then
        printf '# Loaded LAST, from ~/.zshrc — after Oh My Zsh and its theme, after the config\n'
        printf '# repo, after ~/.zsh/zsh-alias.local. Last means what is here wins.\n'
    else
        printf '# Loaded LAST, from ~/.bashrc — after the config repo set its own prompt,\n'
        printf '# after ~/.bash/bash-alias.local. Last means what is here wins.\n'
    fi
    printf '\n'

    printf '# ── environment (settings.local) ──────────────────────────────────────────────\n'
    if [[ -n "$BLE_EDITOR" ]]; then
        printf 'export EDITOR=%q\n' "$BLE_EDITOR"
        printf 'export VISUAL=%q\n' "$BLE_EDITOR"
    fi
    if [[ -n "$F_HEX" && -n "$S_HEX" ]]; then
        # fzf (Ctrl-R, Ctrl-T, vim's :Files, yazi's z): the picked row and the
        # pointer in i3's focused colour, the matched letters and the prompt in
        # its unfocused one. Exact on a truecolor terminal, the nearest of the
        # 256 elsewhere — the same choice the prompt makes.
        printf '# fzf: the picked row in BLE_PRIMARY_COLOR, matches and prompt in BLE_SECONDARY_COLOR.\n'
        printf 'if [ "$COLORTERM" = truecolor ] || [ "$COLORTERM" = 24bit ]; then\n'
        printf '    export FZF_DEFAULT_OPTS="--color=bg+:#%s,fg+:#%s,hl+:#%s,pointer:#%s,marker:#%s,hl:#%s,prompt:#%s,info:#%s"\n' \
            "$F_HEX" "$F_TXT" "$F_TXT" "$F_HEX" "$S_HEX" "$S_HEX" "$S_HEX" "$S_HEX"
        printf 'else\n'
        printf '    export FZF_DEFAULT_OPTS="--color=bg+:%s,fg+:%s,hl+:%s,pointer:%s,marker:%s,hl:%s,prompt:%s,info:%s"\n' \
            "$F_256" "$F_TXT256" "$F_TXT256" "$F_256" "$S_256" "$S_256" "$S_256" "$S_256"
        printf 'fi\n'
        # lazygit reads a list of config files, the last winning; both must
        # exist, or it refuses to start. 95-settings writes the second one.
        printf '# lazygit: its own config.yml, then the border colours from settings.local.\n'
        printf 'if [ -f "$HOME/.config/lazygit/config.yml" ] && [ -f "$HOME/.config/lazygit/focus.local.yml" ]; then\n'
        printf '    export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml,$HOME/.config/lazygit/focus.local.yml"\n'
        printf 'fi\n'
    fi
    [[ -z "$BLE_EDITOR$F_HEX" ]] && \
        printf '# Nothing set in settings.local — nothing exported.\n'
    printf '\n'

    printf '# ── your aliases (aliases, then aliases.local) ────────────────────────────────\n'
    # Before the body, so an aliases.local of yours can still redefine it.
    printf '# Re-apply settings.local, aliases.local and fonts.local, then load the\n'
    printf '# result into THIS shell. No pull, no new terminal: ./boot.sh does the pull.\n'
    printf 'b-apply() {\n'
    printf '    local s=0\n'
    printf '    bash %q/basic/25-idle-poweroff.sh || s=1\n' "$BLE_ROOT"
    printf '    bash %q/basic/95-settings.sh || s=1\n' "$BLE_ROOT"
    printf '    bash %q/basic/99-font-sizes.sh || s=1\n' "$BLE_ROOT"
    printf '    . "$HOME/.%s/%s-ble.local"\n' "$shell_name" "$shell_name"
    printf '    return $s\n'
    printf '}\n\n'
    # Sourced, not copied: an edit to the tracked file shows in the next shell.
    printf '# Every machine'"'"'s aliases, from the repo.\n'
    printf '[ -f %q ] && . %q\n\n' "$BLE_ALIASES_SHARED" "$BLE_ALIASES_SHARED"
    printf '# This machine'"'"'s own (aliases.local), last so they win.\n'
    if [[ -n "$ALIAS_BODY" ]]; then
        printf '%s\n' "$ALIAS_BODY"
    else
        printf '# aliases.local is empty.\n'
    fi
    printf '\n'

    "prompt_block_$shell_name"
}

# What ~/.i3rc/06-colors.local holds, on stdout: focused and unfocused windows
# in the two rolled colours. Tiling mode greys the unfocused ones back (90- wins).
i3_colors_file() {
    local hex unhex text untext
    hex="#$(color_hex "$BLE_I3_BORDER_COLOR")";      text="#$(color_text_on "$BLE_I3_BORDER_COLOR")"
    unhex="#$(color_hex "$BLE_I3_UNFOCUSED_COLOR")"; untext="#$(color_text_on "$BLE_I3_UNFOCUSED_COLOR")"
    printf '# Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR\n'
    printf '# and BLE_SECONDARY_COLOR.\n'
    printf '# Do NOT edit: every run rewrites it. Change the colour in\n'
    printf '# %s/settings.local, then re-run.\n' "${BLE_ROOT/#$HOME/\~}"
    printf '#\n'
    printf '# Named 06- so config.local, which i3 reads after it, still wins.\n'
    printf '# Fields: border, background, text, indicator, child_border.\n'
    printf '# The text is the title bar: white on a dark colour, near-black on a\n'
    printf '# light one, so the title always reads whatever number you pick.\n'
    printf '# The indicator (where the next window opens) is the border colour: no edge shows.\n'
    printf 'client.focused          %s %s %s %s %s\n' "$hex" "$hex" "$text" "$hex" "$hex"
    # focused_inactive: the window that would get the keyboard in a container
    # you are not in. Not focused, so it takes the unfocused colour.
    printf 'client.focused_inactive %s %s %s %s %s\n' "$unhex" "$unhex" "$untext" "$unhex" "$unhex"
    printf 'client.unfocused        %s %s %s %s %s\n' "$unhex" "$unhex" "$untext" "$unhex" "$unhex"
    return 0
}

# What ~/.i3rc/00-no-titlebar.local holds, on stdout: config's own 3px border in
# the style that draws no title bar. Its presence is the whole flag.
i3_titlebar_file() {
    printf '# Written by best-linux-environment — settings.local, BLE_I3_TITLEBAR=false.\n'
    printf '# Do NOT edit: every run rewrites it. Set the key to true to get titles back.\n'
    printf '\n'
    printf '# Named 00-no-titlebar: 00-tiling-border.local, 07-, 08- and config.local are\n'
    printf '# read after it, and desktop_mode.sh reads the file itself as the flag.\n'
    printf '\n'
    printf '# pixel, not normal: the same width as config gives, minus the title bar.\n'
    printf 'for_window [class=".*"] border pixel 3\n'
    printf 'default_floating_border pixel 3\n'
    printf 'default_border          pixel 3\n'
    return 0
}

# What ~/.i3rc/eww/bar.local.conf holds, on stdout: which monitors the top bar
# opens on. Not an i3 directive — eww is a program of its own, and that repo's
# scripts/eww_lib.sh reads this file rather than i3 reading a *.local include.
i3_bar_file() {
    printf '# Written by best-linux-environment — settings.local, BLE_I3_BAR.\n'
    printf '# Do NOT edit: every run rewrites it. Change the key there, then re-run.\n'
    printf '#\n'
    printf '# all  — one bar per monitor, each showing its own workspaces.\n'
    printf '# main — the primary monitor only, with the other monitors workspaces\n'
    printf '#        on it as detached cards.\n'
    printf 'BAR_SCREENS=%s\n' "$BLE_I3_BAR"
    return 0
}

# i3_sweep_titlebar FROM TO  — rules only fire when a window is mapped, so swap
# the style on the open ones too. Width kept, so a per-app 1px is never touched.
i3_sweep_titlebar() {
    local from="$1" to="$2" cmd="" id w
    if ! has_cmd jq; then
        skip "jq not installed — windows already open keep their title bar until reopened."
        return 0
    fi
    while read -r id w; do
        [[ -n "$id" ]] && cmd+="[con_id=$id] border $to $w; "
    done < <(i3-msg -t get_tree 2>/dev/null | jq -r --arg from "$from" '
        def desc: recurse(.nodes[]?, .floating_nodes[]?);
        desc | select(.window != null)
             | select(.border == $from)
             | select(.current_border_width >= 2 and .current_border_width <= 4)
             | "\(.id) \(.current_border_width)"' 2>/dev/null)
    [[ -n "$cmd" ]] || return 0
    i3-msg "${cmd%; }" >/dev/null 2>&1 \
        && ok "Windows already open swapped to 'border $to' too." \
        || warn "Could not swap the border on the windows already open."
}

# The line that loads it, appended once to the rc file. Guarded on the file
# existing, so removing this repo cannot leave you with a shell that errors.
rc_line() {
    printf '[ -f "$HOME/.%s/%s-ble.local" ] && . "$HOME/.%s/%s-ble.local"  # best-linux-environment\n' \
        "$1" "$1" "$1" "$1"
}

# alias_pointer  — the comment line that tells an rc file's editor where aliases go.
alias_pointer() {
    printf '# best-linux-environment: aliases go in %s (every machine) or %s (this one), not here.\n' \
        "${BLE_ALIASES_SHARED/#$HOME/\~}" "${BLE_ALIASES_LOCAL/#$HOME/\~}"
}

# zsh reads $ZDOTDIR/.zshrc when ZDOTDIR is set, and $HOME/.zshrc otherwise —
# wiring the wrong one wires a file nothing loads.
rc_path() {
    case "$1" in
        zsh)  printf '%s/.zshrc' "${ZDOTDIR:-$HOME}" ;;
        bash) printf '%s/.bashrc' "$HOME" ;;
    esac
}

# A broken aliases.local stops the shell files being touched at all, rather than
# being quietly left out of them: the copy already on disk is the last one that
# worked, and keeping it beats stripping every alias off the machine because of
# one missing quote. Fix the file and re-run.
SHELL_DONE=false
if [[ "${FAILED_ALIASES:-false}" == true ]]; then
    warn "Leaving ~/.zsh/zsh-ble.local and ~/.bash/bash-ble.local exactly as they are."
    warn "Fix the quote above and re-run — nothing else on this run is affected."
fi
for shell_name in zsh bash; do
    [[ "${FAILED_ALIASES:-false}" == true ]] && break
    config_dir="$HOME/.$shell_name"
    gen_file="$config_dir/$shell_name-ble.local"
    rc="$(rc_path "$shell_name")"

    # The config repo's own file, not the symlink: no repo, nothing to extend.
    if [[ ! -f "$config_dir/${shell_name}rc" ]]; then
        skip "No $shell_name config wired in (${config_dir/#$HOME/\~}) — nothing to write there."
        continue
    fi
    SHELL_DONE=true

    # A herestring, not a pipe: the right-hand side of a pipe runs in a
    # subshell, and GEN_CHANGED would come back from it unchanged.
    write_gen "$gen_file" <<< "$(shell_file "$shell_name")"

    # A generated zsh file is checked by zsh, when there is one — bash -n would
    # reject the anonymous function and the %F escapes are none of its business.
    if [[ "$DRY_RUN" != true && -f "$gen_file" ]]; then
        if [[ "$shell_name" == zsh ]] && has_cmd zsh; then
            zsh -n "$gen_file" 2>/dev/null || warn "$(basename "$gen_file") does not parse as zsh — open a new shell and check."
        elif [[ "$shell_name" == bash ]]; then
            bash -n "$gen_file" 2>/dev/null || warn "$(basename "$gen_file") does not parse as bash — open a new shell and check."
        fi
    fi

    if [[ -f "$rc" ]]; then
        ensure_line "$rc" "$shell_name-ble\.local" "$(rc_line "$shell_name")"
        [[ "$LINE_ADDED" == true ]] && \
            step "${rc/#$HOME/\~} now loads it last — open a new $shell_name to see the prompt."
        # For whoever edits the rc file next, an agent new to this repo included.
        ensure_line "$rc" "best-linux-environment: aliases go in" "$(alias_pointer)"
    else
        skip "${rc/#$HOME/\~} does not exist — ./setup.sh's $shell_name config writes it."
    fi
done

if [[ "$SHELL_DONE" == false && "${FAILED_ALIASES:-false}" != true ]]; then
    skip "No shell config repo is wired in — run ./setup.sh and pick zsh or bash."
fi

# ── 4. the terminal cursor (Alacritty) ───────────────────────────────────────
# Alacritty merges its imports and the LAST one wins, so this file is listed
# after ~/.cache/alacritty-theme.toml — the file $mod+Shift+t rewrites. That
# ordering is the whole trick: the theme toggle keeps owning the dark/light
# scheme, and the cursor keeps the colour this machine rolled either way.
ALA="$HOME/.alacritty"
if [[ ! -d "$ALA" ]]; then
    skip "${ALA/#$HOME/\~} not cloned yet — no terminal cursor to colour (./setup.sh clones it)."
elif hooked "$ALA/alacritty.toml" "colors.local.toml"; then
    # The text you highlight with the mouse takes i3's focused colour, the one
    # tmux already paints its copy-mode selection with, so a selection looks
    # the same inside tmux and out of it.
    SELECTION=""
    [[ -n "$BLE_I3_BORDER_COLOR" ]] && SELECTION="
# The text you highlight with the mouse: BLE_PRIMARY_COLOR, like tmux's copy mode.
[colors.selection]
background = '0x$(color_hex "$BLE_I3_BORDER_COLOR")'
text = '0x$(color_text_on "$BLE_I3_BORDER_COLOR")'"
    write_gen "$ALA/colors.local.toml" <<EOF
# Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR.
# Do NOT edit: every run rewrites it. Change the colour in
# ${BLE_ROOT/#$HOME/\~}/settings.local, then re-run.
#
# Imported after ~/.cache/alacritty-theme.toml, so \$mod+Shift+t can keep
# swapping dark and light without taking this colour with it.
[colors.cursor]
cursor = '0x$CURSOR_HEX'
# The character the block sits on: dark on a light cursor (every colour in the
# palette), white on a dark one you set yourself, so it always reads.
text = '0x$(color_text_on "$BLE_CURSOR_COLOR")'
$SELECTION
EOF
    # Alacritty watches its own imports and re-reads them, so there is nothing
    # to reload here — the cursor changes colour in the windows already open.
fi

# ── 4b. the terminal opacity (Alacritty) ────────────────────────────────────
# Imported after the theme too, so it wins over the opacity $mod+Shift+t writes.
if [[ ! -d "$ALA" ]]; then
    skip "${ALA/#$HOME/\~} not cloned yet — no terminal opacity to set (./setup.sh clones it)."
elif [[ -z "$BLE_TERMINAL_OPACITY" ]]; then
    drop_gen "$ALA/opacity.local.toml" "the theme (~/.i3rc/scripts/theme.sh)"
elif hooked "$ALA/alacritty.toml" "opacity.local.toml"; then
    write_gen "$ALA/opacity.local.toml" <<EOF
# Written by best-linux-environment — settings.local, BLE_TERMINAL_OPACITY.
# Do NOT edit: every run rewrites it. Change it in ${BLE_ROOT/#$HOME/\~}/settings.local.
[window]
opacity = $BLE_TERMINAL_OPACITY
EOF
fi

# ── 4c. tmux: every focused thing in i3's focused colour ─────────────────────
# mode-style paints the picked row of prefix+s/w and the copy-mode selection.
# The current tab and pane match it; the session name takes the unfocused one.
TMUXRC="$HOME/.tmuxrc"
if [[ ! -d "$TMUXRC" ]]; then
    skip "${TMUXRC/#$HOME/\~} not cloned yet — no tmux highlight to set (./setup.sh clones it)."
elif [[ -z "$BLE_I3_BORDER_COLOR" ]]; then
    drop_gen "$TMUXRC/colors.local.conf" "~/.tmuxrc/config"
    CHANGED_TMUX="$GEN_CHANGED"
elif hooked "$TMUXRC/config" "colors.local.conf"; then
    FOCUS_STYLE="#[bg=#$(color_hex "$BLE_I3_BORDER_COLOR")]#[fg=#$(color_text_on "$BLE_I3_BORDER_COLOR")]"
    SESSION_STYLE="#[bg=#D79921]#[fg=#$(color_text_on "#D79921")]"
    [[ -n "$BLE_I3_UNFOCUSED_COLOR" ]] &&
        SESSION_STYLE="#[bg=#$(color_hex "$BLE_I3_UNFOCUSED_COLOR")]#[fg=#$(color_text_on "$BLE_I3_UNFOCUSED_COLOR")]"
    write_gen "$TMUXRC/colors.local.conf" <<EOF
# Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR.
# Do NOT edit: every run rewrites it. Change it in ${BLE_ROOT/#$HOME/\~}/settings.local.
set -g mode-style "bg=#$(color_hex "$BLE_I3_BORDER_COLOR"),fg=#$(color_text_on "$BLE_I3_BORDER_COLOR")"
# The current tab and pane: i3's focused colour. The format is dracula's, as tab_format.sh leaves it.
set -g window-status-current-format "#[fg=#$(color_text_on "$BLE_I3_BORDER_COLOR")]#[bg=#$(color_hex "$BLE_I3_BORDER_COLOR")] #I#{?#{@name_hidden},, #W} "
set -g pane-active-border-style 'fg=#$(color_hex "$BLE_I3_BORDER_COLOR"),bold'
# The session name, bottom left — its group's, so every terminal shows the hostname, not <host>-2. i3's unfocused colour, the focused one while prefix is held.
set -g status-left "$SESSION_STYLE#{?client_prefix,$FOCUS_STYLE,} #{?session_group,#{session_group},#{session_name}} "
EOF
    CHANGED_TMUX="$GEN_CHANGED"
fi

# ── 4d. the other apps: i3's two colours, primary for the important thing ────
# Every block below follows the rule set at the top: BLE_PRIMARY_COLOR for
# focus, the selection, the current match; BLE_SECONDARY_COLOR for the less
# important thing next to it. Each one writes a file this repo owns whole, read
# by the app after its own config — except the two noted, which edit one key.
GEN_HEAD="Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR. Do NOT edit."

# Vim: the selection and the current search match focused, the other matches
# unfocused. colorscheme.vim sources it from a ColorScheme autocmd, so a running
# vim takes it at its next :colorscheme, a new one at once.
VIMDIR="$HOME/.vim"
if [[ ! -d "$VIMDIR" ]]; then
    skip "${VIMDIR/#$HOME/\~} not cloned yet — no vim selection colour to set (./setup.sh clones it)."
elif [[ -z "$F_HEX" || -z "$S_HEX" ]]; then
    drop_gen "$VIMDIR/focus.local.vim" "~/.vim/config_files/colorscheme.vim"
elif hooked "$VIMDIR/config_files/colorscheme.vim" "focus.local.vim"; then
    write_gen "$VIMDIR/focus.local.vim" <<EOF
" $GEN_HEAD
" The selection and the current match: BLE_PRIMARY_COLOR. The other matches: BLE_SECONDARY_COLOR.
highlight Visual    guibg=#$F_HEX guifg=#$F_TXT gui=NONE ctermbg=$F_256 ctermfg=$F_TXT256 cterm=NONE
highlight IncSearch guibg=#$F_HEX guifg=#$F_TXT gui=bold ctermbg=$F_256 ctermfg=$F_TXT256 cterm=bold
silent! highlight CurSearch guibg=#$F_HEX guifg=#$F_TXT gui=bold ctermbg=$F_256 ctermfg=$F_TXT256 cterm=bold
highlight Search    guibg=#$S_HEX guifg=#$S_TXT gui=NONE ctermbg=$S_256 ctermfg=$S_TXT256 cterm=NONE
EOF
fi

# Yazi: the hovered row and the open tab focused, the hovered row of the parent
# and preview columns unfocused. theme.toml is 55-yazi's file (the flavor, the
# file colours) and yazi reads no other, so this one block in it is ours: marked,
# replaced whole, and kept by 55-yazi when it rewrites the rest.
YAZI_THEME="$HOME/.config/yazi/theme.toml"
YAZI_BEGIN="# >>> best-linux-environment: BLE_I3_BORDER_COLOR and BLE_I3_UNFOCUSED_COLOR (95-settings). Do NOT edit."
YAZI_END="# <<< best-linux-environment"
if [[ ! -f "$YAZI_THEME" ]]; then
    skip "No ${YAZI_THEME/#$HOME/\~} yet — no yazi colours to set (55-yazi writes it)."
else
    yazi_rest="$(sed "/^# >>> best-linux-environment/,/^# <<< best-linux-environment/d" "$YAZI_THEME")"
    yazi_new="$yazi_rest"
    if [[ -n "$F_HEX" && -n "$S_HEX" ]]; then
        yazi_new="$yazi_rest

$YAZI_BEGIN
[indicator]
current = { fg = \"#$F_TXT\", bg = \"#$F_HEX\" }
parent  = { fg = \"#$S_TXT\", bg = \"#$S_HEX\" }
preview = { fg = \"#$S_TXT\", bg = \"#$S_HEX\" }
padding = { open = \"█\", close = \"█\" }

[tabs]
active = { fg = \"#$F_TXT\", bg = \"#$F_HEX\", bold = true }
$YAZI_END"
    fi
    if [[ "$yazi_new" == "$(cat "$YAZI_THEME")" ]]; then
        skip "${YAZI_THEME/#$HOME/\~} colours already current."
    elif [[ "$DRY_RUN" == true ]]; then
        printf '%s  would update:%s the colour block in %s\n' "$C_DIM" "$C_OFF" "${YAZI_THEME/#$HOME/\~}"
    else
        printf '%s\n' "$yazi_new" > "$YAZI_THEME"
        ok "Yazi colours → ${YAZI_THEME/#$HOME/\~} (a new yazi shows them)."
    fi
fi

# lazygit: the focused panel's border focused, the border while you search
# unfocused. The shell file above lists this after config.yml in LG_CONFIG_FILE;
# lazygit refuses a listed file that is missing, so an empty config.yml is made.
LG_DIR="$HOME/.config/lazygit"
if ! has_cmd lazygit && [[ ! -x "$HOME/.local/bin/lazygit" ]]; then
    skip "lazygit not installed — no border colour to set."
elif [[ -z "$F_HEX" || -z "$S_HEX" ]]; then
    drop_gen "$LG_DIR/focus.local.yml" "LG_CONFIG_FILE"
else
    if [[ ! -e "$LG_DIR/config.yml" && "$DRY_RUN" != true ]]; then
        mkdir -p "$LG_DIR" && : > "$LG_DIR/config.yml"
    fi
    write_gen "$LG_DIR/focus.local.yml" <<EOF
# $GEN_HEAD
gui:
  theme:
    activeBorderColor:
      - '#$F_HEX'
      - bold
    searchingActiveBorderColor:
      - '#$S_HEX'
      - bold
EOF
fi

# ncmpcpp: the part of the song played focused, the rest unfocused. ncmpcpp reads
# ~/.config/ncmpcpp/config (the i3 repo's) and then this one; it refuses an option
# set in both, which is why the i3 repo leaves these two out. ncmpcpp counts the
# 256 colours from 1, not 0 ("1" is the terminal's colour 0), so each index is
# written +1: without it the yellow 214 showed as 213, pink.
if ! has_cmd ncmpcpp; then
    skip "ncmpcpp not installed — no progress bar colour to set."
elif [[ -z "$F_256" || -z "$S_256" ]]; then
    drop_gen "$HOME/.ncmpcpp/config" "ncmpcpp"
elif hooked "$HOME/.config/ncmpcpp/config" "best-linux-environment writes"; then
    write_gen "$HOME/.ncmpcpp/config" <<EOF
# $GEN_HEAD
progressbar_elapsed_color = "$((F_256 + 1))"
progressbar_color         = "$((S_256 + 1))"
EOF
fi

# Claude Code: the text you highlight with the mouse focused. A custom theme,
# Claude's dark one with only the selection changed. Claude keeps the text's
# own light colour on it and has no key to change that, so a light focused
# colour (a yellow) is darkened just enough for that text to read: same hue,
# deeper. A dark one is written as it is. settings.json picks it
# only while the theme is still Claude's default, "auto": a theme chosen with
# /theme stays. That key is the only one touched in settings.json. opencode has
# nothing to set: its themes have no selection colour.
CLAUDE_THEME="$HOME/.claude/themes/ble-focus.json"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
# claude_theme_pick FROM TO — settings.json's theme FROM → TO, the file resolved
# first (tmux's install.sh may make it a link). FROM "auto" also matches no key.
claude_theme_pick() {
    local from="$1" to="$2" f cur new
    f="$(readlink -f "$CLAUDE_SETTINGS" 2>/dev/null || printf '%s' "$CLAUDE_SETTINGS")"
    if [[ -f "$f" ]]; then
        cur="$(jq -r '.theme // "auto"' "$f" 2>/dev/null)" \
            || { warn "${CLAUDE_SETTINGS/#$HOME/\~} is not valid JSON — Claude theme left as it is."; return 0; }
    else
        cur=auto
    fi
    [[ "$cur" == "$from" ]] || return 0
    if [[ "$DRY_RUN" == true ]]; then
        printf '%s  would set:%s theme = %s in %s\n' "$C_DIM" "$C_OFF" "$to" "${CLAUDE_SETTINGS/#$HOME/\~}"
        return 0
    fi
    if [[ -f "$f" ]]; then
        new="$(jq --arg t "$to" '.theme = $t' "$f")"
    else
        mkdir -p "$(dirname "$f")"
        new="$(jq -n --arg t "$to" '{theme: $t}')"
    fi
    printf '%s\n' "$new" > "$f"
    ok "Claude theme → $to (a new claude shows it)."
}
if ! have_local_bin claude && ! has_cmd claude; then
    skip "Claude Code not installed — no selection colour to set."
elif ! has_cmd jq; then
    skip "jq not installed — no Claude selection colour to set."
elif [[ -z "$F_HEX" ]]; then
    drop_gen "$CLAUDE_THEME" "Claude's own theme"
    claude_theme_pick custom:ble-focus auto
else
    write_gen "$CLAUDE_THEME" <<EOF
{
  "_comment": "$GEN_HEAD",
  "name": "Focus colour (i3)",
  "base": "dark",
  "overrides": {
    "selectionBg": "#$(color_dark_for_light_text "#$F_HEX")"
  }
}
EOF
    claude_theme_pick auto custom:ble-focus
fi

# ini_set FILE KEY VALUE  — set KEY=VALUE under [General] of an app's own ini file,
# leaving every other line alone. For the files an app writes itself.
ini_set() {
    local f="$1" key="$2" value="$3"
    if [[ -f "$f" ]] && grep -qxF "$key=$value" "$f"; then return 1; fi
    [[ "$DRY_RUN" == true ]] && {
        printf '%s  would set:%s %s=%s in %s\n' "$C_DIM" "$C_OFF" "$key" "$value" "${f/#$HOME/\~}"; return 1; }
    mkdir -p "$(dirname "$f")"
    [[ -f "$f" ]] || printf '[General]\n' > "$f"
    grep -qx '\[General\]' "$f" || printf '[General]\n' >> "$f"
    if grep -q "^$key=" "$f"; then
        sed -i "s|^$key=.*|$key=$value|" "$f"
    else
        sed -i "/^\[General\]\$/a $key=$value" "$f"
    fi
    return 0
}

# Flameshot: the frame of the area you capture and its buttons focused, the
# picked tool unfocused. Its own ini, which its settings dialog also writes: only
# these two keys are touched. A running flameshot watches the file.
if ! has_cmd flameshot; then
    skip "flameshot not installed — no capture colour to set."
elif [[ -n "$F_HEX" && -n "$S_HEX" ]]; then
    FS_INI="$HOME/.config/flameshot/flameshot.ini"
    fs_changed=false
    ini_set "$FS_INI" uiColor "#$F_HEX" && fs_changed=true
    ini_set "$FS_INI" contrastUiColor "#$S_HEX" && fs_changed=true
    [[ "$fs_changed" == true ]] && ok "Flameshot colours → ${FS_INI/#$HOME/\~}."
    [[ "$fs_changed" == false && "$DRY_RUN" != true ]] && skip "Flameshot colours already current."
fi

# The lock screen: a ring in the focused colour round the well i3lock types in.
# b-lock reads this file, and draws its picture again when it changes.
if is_server; then
    :
elif [[ -z "$F_HEX" ]]; then
    drop_gen "$HOME/.config/b-lock/focus.local" "b-lock"
else
    write_gen "$HOME/.config/b-lock/focus.local" <<< "$F_HEX"
    CHANGED_LOCK="$GEN_CHANGED"
fi

# The login screen: the focused password field, its selection and the Log In
# button in the focused colour. A root file, so it needs sudo: a boot run has
# none and leaves the last one (or 30-lightdm's empty one) in place.
LOGIN_FOCUS=/usr/share/themes/BLE-Retro/gtk-3.0/focus.local.css
if is_server || [[ ! -d "$(dirname "$LOGIN_FOCUS")" ]]; then
    :
elif [[ -n "$F_HEX" ]]; then
    login_new="/* $GEN_HEAD */
@define-color accent    #$F_HEX;
@define-color on_accent #$F_TXT;"
    if [[ "$login_new" == "$(cat "$LOGIN_FOCUS" 2>/dev/null)" ]]; then
        skip "Login screen colour already current."
    elif [[ "$DRY_RUN" != true ]] && ! can_sudo; then
        skip "No sudo — the login screen keeps its colour until ./setup.sh."
    else
        login_tmp="$(mktemp)"
        printf '%s\n' "$login_new" > "$login_tmp"
        install_root_file 0644 "$login_tmp" "$LOGIN_FOCUS" \
            && { [[ "$DRY_RUN" == true ]] || ok "Login screen colour → $LOGIN_FOCUS (next logout)."; } || true
        rm -f "$login_tmp"
    fi
fi

# ── 5. i3: the window colours, the title bars ──────────────────────────────
I3="$HOME/.i3rc"
if [[ ! -d "$I3" ]]; then
    skip "${I3/#$HOME/\~} not cloned yet — no window colours to set (./setup.sh clones it)."
elif ! grep -Fq 'include ~/.i3rc/*.local' "$I3/config" 2>/dev/null; then
    warn "${I3/#$HOME/\~}/config does not include ~/.i3rc/*.local — pull that repo, the hook lives there."
else
    # The window colours. Always written: the roll above always leaves both
    # i3 keys with a value, so there is no "unset" case to drop.
    write_gen "$I3/06-colors.local" <<< "$(i3_colors_file)"
    CHANGED_I3="$GEN_CHANGED"

    # The title bars. The file's presence is the flag, for i3 and for the
    # tiling switch alike — there is no "titles on" file, only its absence.
    if [[ "$BLE_I3_TITLEBAR" == false ]]; then
        write_gen "$I3/00-no-titlebar.local" <<< "$(i3_titlebar_file)"
        hooked "$I3/scripts/desktop_mode.sh" "00-no-titlebar.local" || \
            warn "The tiling desktop will put the title bars back on its next switch."
    else
        drop_gen "$I3/00-no-titlebar.local" "~/.i3rc/config"
    fi
    if [[ "$GEN_CHANGED" == true ]]; then
        CHANGED_I3=true
        SWEEP_TITLEBAR=true
    fi

    # The monitors the top bar opens on. No i3 reload can move it — the bar is
    # eww, so a change here re-runs that repo's own launcher in section 8.
    if [[ -n "$BLE_I3_BAR" ]]; then
        if hooked "$I3/scripts/eww_lib.sh" "bar.local.conf"; then
            write_gen "$I3/eww/bar.local.conf" <<< "$(i3_bar_file)"
            CHANGED_BAR="$GEN_CHANGED"
        fi
    else
        drop_gen "$I3/eww/bar.local.conf" "~/.i3rc/scripts/eww_lib.sh"
        CHANGED_BAR="$GEN_CHANGED"
    fi

    # Your own text after the workspaces. The bar polls the file, so no reload.
    if [[ -n "$BLE_BAR_TEXT" ]]; then
        hooked "$I3/eww/eww.yuck" "bar-text.local" &&
            write_gen "$I3/eww/bar-text.local" <<< "$BLE_BAR_TEXT"
    else
        drop_gen "$I3/eww/bar-text.local" "~/.i3rc/eww/eww.yuck"
    fi

    # The bar's colour. b-wallpaper writes it, so a new wallpaper can repaint it;
    # unset still leaves the file, empty, because eww.scss imports it.
    if hooked "$I3/eww/eww.scss" "color.local.scss"; then
        bar_scss="$I3/eww/color.local.scss"
        if [[ -z "$BLE_BAR_COLOR" ]]; then
            write_gen "$bar_scss" <<'EOF'
// Written by best-linux-environment — settings.local sets no BLE_BAR_COLOR, so
// the bar keeps eww.scss's own colour. The file stays: eww.scss imports it.
EOF
        elif [[ "$DRY_RUN" == true ]]; then
            printf '%s  would paint:%s the top bar %s\n' "$C_DIM" "$C_OFF" "$BLE_BAR_COLOR"
        else
            before="$(cat "$bar_scss" 2>/dev/null || true)"
            if bash "$BLE_ROOT/wallpapers/b-wallpaper" bar "$BLE_BAR_COLOR"; then
                [[ "$before" == "$(cat "$bar_scss")" ]] \
                    && skip "Top bar colour already $BLE_BAR_COLOR." \
                    || ok "Top bar colour: $BLE_BAR_COLOR."
            else
                warn "Could not paint the top bar $BLE_BAR_COLOR."
            fi
        fi
    fi

    # The current workspace on the bar, in the focused window's colour, and the
    # fill of the volume bar (eww.scss stripes it past 100% and muted) and of the
    # media progress bar under the title. The window
    # counter and your text sit on one chip: the primary colour behind, all
    # the text on it in the secondary one. No neutral fallback: a pair that does
    # not read on each other is the user's pick.
    # A running eww does not see a changed import: section 8 reloads it.
    if hooked "$I3/eww/eww.scss" "focus.local.scss"; then
        focus_c="$(color_hex "$BLE_I3_BORDER_COLOR")"
        chip_bg="$focus_c"
        chip_fg="$(color_hex "$BLE_I3_UNFOCUSED_COLOR")"
        write_gen "$I3/eww/focus.local.scss" <<EOF
// Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR. Do NOT edit.
.ws.focused { background: #${focus_c}; color: #$(color_text_on "$BLE_I3_BORDER_COLOR"); }
.bartext { color: #${chip_fg}; }
.wincount .vis { color: #${chip_fg}; }
.wincount .all { color: #${chip_fg}; }
.chip.first { background: #${chip_bg}; }
.chip.second { background: #${chip_bg}; }
.chip.second .sep { color: #${chip_fg}; }
.volbar highlight { background-color: #$(color_hex "$BLE_I3_BORDER_COLOR"); }
.pbar progress { background-color: #${focus_c}; }
EOF
        CHANGED_BAR_STYLE="$GEN_CHANGED"
    fi

    # The launcher and the power menu: border and picked row focused, the prompt
    # unfocused. rofi reads its theme at every start, so there is nothing to reload.
    focus_hex="#$(color_hex "$BLE_I3_BORDER_COLOR")";   focus_text="#$(color_text_on "$BLE_I3_BORDER_COLOR")"
    second_hex="#$(color_hex "$BLE_I3_UNFOCUSED_COLOR")"; second_text="#$(color_text_on "$BLE_I3_UNFOCUSED_COLOR")"
    if hooked "$I3/rofi/launcher.rasi" "focus.local.rasi"; then
        write_gen "$I3/rofi/focus.local.rasi" <<EOF
/* Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR. Do NOT edit. */
* { accent: $focus_hex; on-accent: $focus_text; second: $second_hex; on-second: $second_text; }
EOF
    fi

    # GTK: menus hover, selected rows and selected text in the focused colour
    # (cat_accent is what gtk.css and retro.css paint them with; the theme_*
    # pair is what GTK3 apps on the stock theme use); a row under the mouse
    # that is not selected gets the unfocused one, faintly. A running app
    # keeps its old CSS.
    for gtk_dir in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
        hooked "$gtk_dir/gtk.css" "focus.local.css" || continue
        write_gen "$gtk_dir/focus.local.css" <<EOF
/* Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR. Do NOT edit. */
@define-color cat_accent    $focus_hex;
@define-color cat_on_accent $focus_text;
@define-color cat_second    $second_hex;
@define-color theme_selected_bg_color $focus_hex;
@define-color theme_selected_fg_color $focus_text;
selection { background-color: $focus_hex; color: $focus_text; }
listview > row:hover:not(:selected),
.navigation-sidebar > row:hover:not(:selected),
treeview.view:hover:not(:selected) { background-color: alpha($second_hex, 0.35); }
EOF
    done

    # Notifications: a drop-in dunst reads after its dunstrc. Normal ones framed
    # focused, low ones unfocused; critical stays red.
    if [[ -f "$HOME/.config/dunst/dunstrc" ]]; then
        write_gen "$HOME/.config/dunst/dunstrc.d/50-focus.local.conf" <<EOF
# Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR and BLE_SECONDARY_COLOR. Do NOT edit.
[global]
    frame_color = "$focus_hex"
[urgency_low]
    frame_color = "$second_hex"
[urgency_normal]
    frame_color = "$focus_hex"
EOF
        CHANGED_DUNST="$GEN_CHANGED"
    fi

    # The desktop mode. desktop_mode.sh owns it; 90-tiling-mode.local and
    # 85-layer-mode.local are its flags. Unset leaves $mod+Control+space and
    # $mod+y alone in charge.
    DESKTOP_MODE="$I3/scripts/desktop_mode.sh"
    if [[ -z "$BLE_I3_DESKTOP" ]]; then
        :
    elif [[ ! -x "$DESKTOP_MODE" ]]; then
        warn "${DESKTOP_MODE/#$HOME/\~} missing — pull that repo, BLE_I3_DESKTOP needs it."
    elif [[ "$("$DESKTOP_MODE" status)" == "$BLE_I3_DESKTOP" ]]; then
        skip "i3 desktop already $BLE_I3_DESKTOP."
    elif [[ "$DRY_RUN" == true ]]; then
        printf '%s  would switch:%s the i3 desktop to %s\n' "$C_DIM" "$C_OFF" "$BLE_I3_DESKTOP"
    else
        # No i3 running (boot): the script fails at its reload, after writing the
        # flag files — so judge by the mode it leaves, not by its exit code.
        "$DESKTOP_MODE" "$BLE_I3_DESKTOP" >/dev/null 2>&1 || true
        if [[ "$("$DESKTOP_MODE" status)" == "$BLE_I3_DESKTOP" ]]; then
            ok "i3 desktop: $BLE_I3_DESKTOP."
        else
            warn "Could not switch the i3 desktop to $BLE_I3_DESKTOP — \$mod+Control+space does it."
        fi
    fi

    # The one thing that silently undoes this file: config.local sorts after
    # 06-colors.local, so a colour left in there wins.
    if [[ -f "$I3/config.local" ]]; then
        for cls in focused focused_inactive unfocused; do
            grep -Eq "^[[:space:]]*client\.${cls}[[:space:]]" "$I3/config.local" || continue
            warn "~/.i3rc/config.local also sets client.$cls — that one wins, and settings.local's colour is ignored."
            warn "Delete its 'client.$cls …' line to let settings.local decide."
        done
    fi
fi

# ── 6. Firefox: its own title bar, its selection colours, its selected tab ──
# The repo's install.sh appends user.settings.local.js to user.js, where the
# last pref wins — same trick fonts.local uses next door for the sizes.
FF="$HOME/.firefox"
CHANGED_FIREFOX=false
if [[ ! -d "$FF" ]]; then
    skip "${FF/#$HOME/\~} not cloned yet — no Firefox pref to set (./setup.sh clones it)."
elif hooked "$FF/install.sh" "user.settings.local.js"; then
    FF_PREFS=""
    if [[ -n "$BLE_FIREFOX_TITLEBAR" ]]; then
        # 1 puts the tabs in the title bar, so Firefox draws none of its own; 0
        # gives it back. i3 draws a title bar of its own either way.
        [[ "$BLE_FIREFOX_TITLEBAR" == true ]] && IN_TITLEBAR=0 || IN_TITLEBAR=1
        FF_PREFS+="// BLE_FIREFOX_TITLEBAR
user_pref(\"browser.tabs.inTitlebar\", $IN_TITLEBAR);
"
    fi
    if [[ -n "$F_HEX" && -n "$S_HEX" ]]; then
        # Selected text and the current find-in-page match in the focused colour,
        # the other matches of "Highlight All" in the unfocused one.
        # The current match one step off the selection colour: when the two are
        # equal, Firefox paints the match in the INVERSE colour while its window
        # has focus (#fdb825 came out #0247da blue). One step is not visible.
        F_FIND="$(color_nudge "$F_HEX")"
        FF_PREFS+="// BLE_PRIMARY_COLOR: selected text and the current find match
user_pref(\"ui.highlight\", \"#$F_HEX\");
user_pref(\"ui.highlighttext\", \"#$F_TXT\");
user_pref(\"ui.textSelectAttentionBackground\", \"#$F_FIND\");
user_pref(\"ui.textSelectAttentionForeground\", \"#$F_TXT\");
// BLE_SECONDARY_COLOR: the other matches of Highlight All
user_pref(\"ui.textHighlightBackground\", \"#$S_HEX\");
user_pref(\"ui.textHighlightForeground\", \"#$S_TXT\");
"
    fi
    if [[ -n "$FF_PREFS" ]]; then
        write_gen "$FF/user.settings.local.js" <<EOF
// Written by best-linux-environment — settings.local.
// Do NOT edit: every run rewrites it. Change the keys there, then re-run.
$FF_PREFS
EOF
    else
        drop_gen "$FF/user.settings.local.js" "~/.firefox/user.js"
    fi
    CHANGED_FIREFOX="$GEN_CHANGED"

    # The selected tab in the focused window's colour. A stylesheet, not a pref:
    # userChrome.css imports this file and paints the tab from its two variables,
    # the way fonts.local hands it the chrome font size next door.
    if hooked "$FF/chrome/userChrome.css" "userChrome.settings.local.css"; then
        if [[ -n "$F_HEX" ]]; then
            write_gen "$FF/chrome/userChrome.settings.local.css" <<EOF
/* Written by best-linux-environment — settings.local, BLE_PRIMARY_COLOR.
   Do NOT edit: every run rewrites it. userChrome.css paints the selected tab
   from these two; without them, the theme's own colours stand. */
:root { --ble-focus-color: #$F_HEX; --ble-focus-text: #$F_TXT; }
EOF
        else
            drop_gen "$FF/chrome/userChrome.settings.local.css" "~/.firefox/chrome/userChrome.css"
        fi
        [[ "$GEN_CHANGED" == true ]] && CHANGED_FIREFOX=true
    fi
fi

# ── 6c. Vimium C: its link hints and its find in the primary colour ─────────
# One CSS file per browser repo. Each repo's own install puts it after the
# repo's CSS, into the synced settings (a fresh install) AND into the copy of
# Vimium C already installed, while the browser is closed: so a colour change
# here reaches the hints (f / F) and the matches of its find (/) at the next run.
# ASCII only: Firefox stores a non-Latin-1 string in another encoding.
CHANGED_VIMIUM=()
for VC_TOOL in firefox chrome brave; do
    VC_DIR="$HOME/.$VC_TOOL"
    [[ -d "$VC_DIR" ]] || continue
    # Firefox writes it in install.sh; Chrome and Brave in launch.sh, which
    # their install.sh runs and the menu entry runs again at every start.
    VC_HOOK="$VC_DIR/launch.sh"
    [[ "$VC_TOOL" == firefox ]] && VC_HOOK="$VC_DIR/install.sh"
    hooked "$VC_HOOK" "vimium-c-colors.local.css" || continue
    if [[ -n "$F_HEX" ]]; then
        write_gen "$VC_DIR/vimium-c-colors.local.css" <<EOF
/* Written by best-linux-environment - settings.local, BLE_PRIMARY_COLOR.
   Do NOT edit: every run rewrites it. Comes after the repo's CSS, so it wins. */
/* Link hints (f / F) */
.LH, .D>.LH, .HM>.LH { background: #$F_HEX !important; border-color: #$F_HEX !important; color: #$F_TXT !important; }
.LH > .MC { color: #$F_TXT !important; opacity: 0.4; }
.LH > .MC ~ span { color: #$F_TXT !important; }
/* Find (/): the matches on the page */
/* #find:selection */
::selection { background: #$F_HEX !important; color: #$F_TXT !important; }
EOF
    else
        drop_gen "$VC_DIR/vimium-c-colors.local.css" "the repo's vimium-c-settings.json"
    fi
    [[ "$GEN_CHANGED" == true ]] && CHANGED_VIMIUM+=("$VC_TOOL")
done

# ── 6b. the trackpad speed ───────────────────────────────────────────────────
# An Xorg file, so it holds for every login and every reconnect; root's, so it
# is written only when it changed. Section 8 sets the touchpads already there.
TRACKPAD_CONF="${BLE_XORG_CONF_DIR:-/etc/X11/xorg.conf.d}/60-ble-trackpad-speed.conf"
TRACKPAD_LIVE=""
if is_server; then
    [[ -z "$BLE_TRACKPAD_SPEED" ]] || skip "Server profile — no trackpad speed to set."
elif [[ -n "$BLE_TRACKPAD_SPEED" ]]; then
    TRACKPAD_LIVE="$BLE_TRACKPAD_SPEED"
    trackpad_new="$(cat <<EOF
# Written by best-linux-environment — settings.local, BLE_TRACKPAD_SPEED.
# Do NOT edit: every run rewrites it. Change the key there, then b-apply.
Section "InputClass"
    Identifier      "best-linux-environment trackpad speed"
    MatchIsTouchpad "on"
    MatchDriver     "libinput"
    Option          "AccelSpeed" "$BLE_TRACKPAD_SPEED"
EndSection
EOF
)"
    if [[ "$trackpad_new" == "$(cat "$TRACKPAD_CONF" 2>/dev/null)" ]]; then
        skip "Trackpad speed already $BLE_TRACKPAD_SPEED."
    elif [[ "$DRY_RUN" != true ]] && ! can_sudo; then
        warn "sudo unavailable — trackpad speed $BLE_TRACKPAD_SPEED is set for now, not for the next login."
    else
        trackpad_tmp="$(mktemp)"
        printf '%s\n' "$trackpad_new" > "$trackpad_tmp"
        run sudo install -D -m 0644 "$trackpad_tmp" "$TRACKPAD_CONF" \
            && { [[ "$DRY_RUN" == true ]] || ok "Trackpad speed: $BLE_TRACKPAD_SPEED."; } \
            || warn "Could not write $TRACKPAD_CONF."
        rm -f "$trackpad_tmp"
    fi
    # xinput is what changes the speed without a logout.
    has_cmd xinput || apt_ensure xinput
elif [[ -e "$TRACKPAD_CONF" ]]; then
    # Back to libinput's own default, now and from the next login.
    remove_files --sudo "$TRACKPAD_CONF" && TRACKPAD_LIVE=0
fi

# ── 7. git ───────────────────────────────────────────────────────────────────
# Asserted, not seeded: basic/05-defaults.sh sets what is missing and leaves
# your own values alone, but a value in settings.local IS your own value, said
# once for every machine.
if ! has_cmd git; then
    skip "git not installed yet — its settings are applied on the next run."
else
    git_assert() {
        local key="$1" value="$2" current
        [[ -n "$value" ]] || return 0
        current="$(git config --global --get "$key" 2>/dev/null || true)"
        if [[ "$current" == "$value" ]]; then
            skip "git $key already $value."
        elif [[ "$DRY_RUN" == true ]]; then
            printf '%s  would set:%s git config --global %s %s\n' "$C_DIM" "$C_OFF" "$key" "$value"
        else
            git config --global "$key" "$value"
            ok "git $key = $value"
        fi
    }
    git_assert user.name  "$BLE_GIT_NAME"
    git_assert user.email "$BLE_GIT_EMAIL"
    git_assert core.editor "$BLE_EDITOR"
fi

# ── 8. apply it to what is running ───────────────────────────────────────────
[[ "$DRY_RUN" == true ]] && { ok "Settings ready."; exit 0; }

if [[ "${CHANGED_I3:-false}" == true && -n "${DISPLAY:-}" ]] && has_cmd i3-msg \
   && i3-msg -t get_version >/dev/null 2>&1; then
    i3-msg -q reload >/dev/null 2>&1 && ok "i3 reloaded — it uses the new settings." \
        || warn "i3 reload failed."
    if [[ "${SWEEP_TITLEBAR:-false}" == true ]]; then
        if [[ "$BLE_I3_TITLEBAR" == false ]]; then
            i3_sweep_titlebar normal pixel
        else
            i3_sweep_titlebar pixel normal
        fi
    fi
fi

# Every running tmux server re-reads its config. Dropping the file leaves the old
# colour until tmux restarts: nothing in the config sets it back.
if [[ "${CHANGED_TMUX:-false}" == true ]] && has_cmd tmux && tmux list-sessions >/dev/null 2>&1; then
    tmux source-file "$HOME/.tmux.conf" >/dev/null 2>&1 && ok "tmux re-sourced — new highlight and session colour." \
        || warn "tmux reload failed — check ~/.tmux.conf."
fi

# The bar is eww, not i3: an i3 reload does not move it, only its own launcher
# does — and that one is a no-op when the bars are already where they belong.
if [[ "${CHANGED_BAR:-false}" == true && -n "${DISPLAY:-}" && -x "$I3/scripts/launch_eww.sh" ]] \
   && has_cmd i3-msg && i3-msg -t get_version >/dev/null 2>&1; then
    step "Re-opening the top bar: ${BLE_I3_BAR:-whatever the i3 repo says}"
    "$I3/scripts/launch_eww.sh" >/dev/null 2>&1 \
        && ok "Top bar: $([[ "$BLE_I3_BAR" == main ]] && printf 'the primary monitor only.' || printf 'one per monitor.')" \
        || warn "Could not re-open the bar — \$mod+Shift+r restarts i3 and tries again."
fi

# A new style only reaches a running bar on `eww reload`; no bar, nothing to do.
if [[ "${CHANGED_BAR_STYLE:-false}" == true && -n "${DISPLAY:-}" ]] && has_cmd eww; then
    eww -c "$I3/eww" reload >/dev/null 2>&1 && ok "Top bar reloaded — new workspace colour." \
        || skip "No top bar running — it takes the new colour when it opens."
fi

# dunst reads its drop-ins only on start or on `dunstctl reload`.
if [[ "${CHANGED_DUNST:-false}" == true ]] && has_cmd dunstctl && pgrep -x dunst >/dev/null 2>&1; then
    dunstctl reload >/dev/null 2>&1 && ok "Notifications reloaded — new frame colour." \
        || warn "dunst reload failed."
fi

# The lock picture carries the ring: draw it now, so the next lock does not wait.
if [[ "${CHANGED_LOCK:-false}" == true && -n "${DISPLAY:-}" ]] && has_cmd b-lock; then
    b-lock image >/dev/null 2>&1 && ok "Lock screen redrawn — new ring colour." \
        || skip "Could not redraw the lock picture now — b-lock draws it at the next lock."
fi

# Firefox reads its prefs out of the profile, and only its own install.sh puts
# them there. Re-run for that one repo, and only when the pref actually moved.
# Vimium C's colours ride the same re-run: Firefox's install.sh writes them.
[[ " ${CHANGED_VIMIUM[*]} " == *" firefox "* ]] && CHANGED_FIREFOX=true
if [[ "$CHANGED_FIREFOX" == true && -x "$FF/install.sh" ]]; then
    step "Re-applying the Firefox config, so the new pref or colour reaches the profile"
    bash "$BLE_ROOT/basic/10-tools.sh" firefox || warn "Could not re-apply ~/.firefox."
    warn "Restart Firefox to see it."
fi

# Chrome and Brave: their install.sh hands Vimium C's new colours to the profile
# (it waits while the browser is open; the menu entry writes them at the next start).
for VC_TOOL in "${CHANGED_VIMIUM[@]}"; do
    [[ "$VC_TOOL" == firefox || ! -x "$HOME/.$VC_TOOL/install.sh" ]] && continue
    step "Re-applying the $VC_TOOL config, so Vimium C gets the new colour"
    bash "$BLE_ROOT/basic/10-tools.sh" "$VC_TOOL" || warn "Could not re-apply ~/.$VC_TOOL."
done

# Every touchpad plugged in now: the ones with a tap setting and a speed.
if [[ -n "$TRACKPAD_LIVE" && -n "${DISPLAY:-}" ]] && has_cmd xinput; then
    for id in $(xinput list --id-only 2>/dev/null); do
        props="$(xinput list-props "$id" 2>/dev/null)" || continue
        [[ "$props" == *"libinput Tapping Enabled ("* && "$props" == *"libinput Accel Speed ("* ]] || continue
        xinput set-prop "$id" "libinput Accel Speed" "$TRACKPAD_LIVE" 2>/dev/null \
            && ok "Trackpad $id: speed $TRACKPAD_LIVE, live." \
            || warn "Could not set the speed of trackpad $id."
    done
fi

# Nothing can push a new prompt into a shell that already exists, so say it
# rather than pretending the run finished the job.
if [[ "$SHELL_DONE" == true ]]; then
    skip "Shells already open keep their old prompt and aliases — open a new one."
fi

[[ "${FAILED_ALIASES:-false}" == true ]] && exit 1
ok "Settings ready."

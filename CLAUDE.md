# CLAUDE.md

## "Commit" covers the sibling repos too

This repo works hand in hand with the repos it clones, so when I say "commit" (or "push"),
check them all, not only this one:

- every git repo under `~/linux-configuration/` (i3, bash, vim, tmux, …)
- `~/code/skills`

Run `git status` in each. Commit the ones with changes, each with its own message,
following the global commit rules. Push only if my latest message says "push" (see the
global rules). Tell me which repos you touched.

## Aliases, settings and style live here, never in the home files

I want all my shell configuration in this folder, in one place. So never add an alias, a
function, a variable or a colour by hand to `~/.bashrc`, `~/.zshrc`, `~/.bash_aliases` or
`~/.profile`, and don't make a personal command as a loose link in `~/.local/bin`.

| What | Where |
|---|---|
| An alias or function of mine (the default place) | `aliases.local` (git-ignored, this PC) |
| An alias that every PC must get, with nothing private in it | `aliases` (tracked in git) |
| Colours, editor, style and other settings | `settings.local` |
| Font sizes | `fonts.local` |
| An app, a system setting, a new feature | a module in `basic/` or `advanced/` |

- After editing a `.local` file run `b-apply` (from a script: `bash basic/95-settings.sh`): the
  shells read a generated copy, so without it a new alias does not exist.
- Never edit the generated files (`~/.bash/bash-ble.local`, `~/.zsh/zsh-ble.local`): every run
  rewrites them.
- A long script can stay in its own repo. Its alias goes here and points to it.
- Lines that this repo or an app's installer writes in the home files are fine.
- If you find an alias of mine in a home file, move it here and tell me.

## `./setup.sh` is the command that must always work

When I update or change this machine by hand (install, remove, reconfigure), I always run
`bash ./setup.sh`. It is the one entry point I use, so it must work well every time.

- Every change to this repo must keep `./setup.sh` working: installing, uninstalling
  (the "you unticked these" list), and re-running on a machine already set up.
- A fix in a module (`advanced/*.sh`, `basic/*.sh`) is not done until the path
  `./setup.sh` takes to reach it works too.
- If something can only be fixed by hand, `./setup.sh` is broken: fix the script.

## Tests: `./tests/run.sh`

Everything runs in Docker, so the machine is never touched. Run it on every change.

- `./tests/run.sh` — shellcheck + the bats unit tests (seconds). Must pass on every change.
- `./tests/run.sh e2e` — the real `./setup.sh` in a fresh Ubuntu 26.04 container: install
  an app, untick and uninstall it, re-run. Must pass when `setup.sh`, `lib/`,
  `modules.conf` or a module changes. Logs land in `tests/e2e/logs/`.
- A bug fix gets a test that fails without the fix (see `tests/unit/`). apt, dpkg and sudo
  are faked in `tests/unit/helpers.bash`.
- `BLE_ANSWERS=FILE` answers the lists of `./setup.sh` without a terminal (format in
  `lib/ui.sh`). Tests use it; an answer that matches no row stops the run.
- shellcheck fails on any warning; `.shellcheckrc` says which codes are off and why.

## The two colours: primary and secondary

Every PC has two colours, in `settings.local` (Warhammer 40k Space Marine chapter colours,
one chapter per PC, e.g. Dark Angels on pallante):

- **Primary** = `BLE_PRIMARY_COLOR` (the focused i3 window, the prompt path, the cursor). Use it for the important
  thing: focus, the text you select, the current match, the active tab or row.
- **Secondary** = `BLE_SECONDARY_COLOR` (the unfocused windows, `user@host`). Use it for the less
  important thing next to it: other matches, a hover, the rest of a bar.

When I say "the primary colour", I mean this one, never a theme's own accent.
`basic/95-settings.sh` (sections 4 and 4d) writes both colours into every app that can take
them: Alacritty, tmux, vim, yazi, lazygit, ncmpcpp, Claude Code, flameshot and others.
A new app that has a selection or focus colour gets a block there too.

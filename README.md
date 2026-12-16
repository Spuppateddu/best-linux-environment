# best-linux-environment

Commands to replicate my personal Ubuntu setup on a fresh **Ubuntu 26.04 LTS**.

![The setup: i3 tiling the screen, Alacritty, fastfetch, the temperature logger and Firefox](pictures/i3_tiling.png)

What a machine looks like after `./setup.sh`: i3 tiling the screen, Firefox with
no browser UI, `fastfetch` and the `temps` logger in Alacritty windows, all on
the same single font — Cascadia Code NF — and the same colours.

**Two files.** One you run, one the machine runs. There are no modes to pick and
no arguments to remember:

| | `./setup.sh` | `./boot.sh` |
| --- | --- | --- |
| Who starts it | you | the `@reboot` cron |
| Installs something new | ✅ | ❌ never |
| Asks you anything | ✅ once, up front — the shell, then checkbox lists | ❌ never |
| Pulls every repo, re-applies the configs | ✅ | ✅ |
| Moves versions forward (latest binaries) | ✅ | ✅ |
| **Rewrites config you edited** | ✅ — this is the reset | ❌ never |

`setup.sh` **decides**: it is the only thing that installs anything, the only
thing that asks a question, and running it again is the reset. `boot.sh`
**maintains**: it pulls, re-applies and refreshes, and it is incapable of making
a decision on your behalf — which is what makes it safe to run at every boot.

Both are **idempotent**: nothing already done is done twice, and a file that
already matches is not even rewritten.

## Quick start

```bash
git clone https://github.com/Spuppateddu/best-linux-environment.git ~/best-linux-environment
cd ~/best-linux-environment
./setup.sh
```

Preview without changing anything — both take `--dry-run`:

```bash
./setup.sh --dry-run
./boot.sh --dry-run
```

The repo is expected to live at `~/best-linux-environment`; every config repo it
manages is cloned side by side into **`~/linux-configuration/`** — one folder
holding all of them, so there is a single place to browse, edit and back up. The
hidden `$HOME` path each tool is known by (`~/.zsh` or `~/.bash`, `~/.vim`,
`~/.tmuxrc`, `~/.temps`, `~/.alacritty`, `~/.i3rc`, `~/.firefox`) stays behind as
a **symlink** to it.

That folder sits *beside* this repo rather than inside it, deliberately: inside,
it would have to be gitignored, and a gitignored directory inside a git repo is
what `git clean -xfd` deletes — taking every checkout and any uncommitted work
with it.

## How `setup.sh` asks

The design rule is **one question, every option visible**, rather than a stream
of yes/no prompts you have to sit through. A run goes:

1. **Mass install** — everything in the `necessary` tier, in a single `apt-get`
   call. Not asked about.
2. **Every question, together** — starting with the shell (zsh or bash), then a
   checkbox list of extra apps, plus vim's language support and Firefox's add-ons
   as two more, instead of a prompt each. Then which browsers to empty every few
   days ([Browser clean](#-browser-clean)), and whether to keep your rolled
   colours or roll them all again. Your config repos are not asked: they always
   go in.
3. **Install** — from here nothing stops to ask. The answers are already in hand,
   including the ones the config repos' own installers would have wanted.
4. **Result** — what went in, what failed, what you ticked that still isn't
   there, and your two colours, each with a swatch, so what was rolled is on
   screen and not only in a file.

The shell comes first, because every list after it depends on the answer. It is
the one question here with exactly one answer, so it is the one list you cannot
untick your way out of — ↑/↓ move the dot, enter confirms it:

```
══ Which shell does this machine log in with? ══
   Both configs can sit on the machine; only this one gets 'chsh'.
   ↑/↓ pick one · enter confirm

 ❯ (•) zsh — Oh My Zsh, the gnzh prompt, ghost-text autosuggestions, live syntax highlighting   current login shell · config already installed
   ( ) bash — the same prompt and the same aliases, no framework, nothing third-party in your shell
```

Your config repos come next, and they are **not** a list: the whole `necessary`
tier exists to serve them, so they always go in. Only the shell config you just
picked is installed, not the other one. One line names them:

```
▸ Core config repos, always installed: bash-config vim tmux temps alacritty i3 firefox-config
```

Then the checkbox lists, driven the same way but ticking freely.

Without a terminal (a pipe, CI) the lists print and every default stands — there
is nobody to ask, and silently taking the defaults is the only honest answer. For
the shell question the default is **your current login shell**, so a run with
nobody watching never changes it.

## The three tiers

Everything this repo can install is one line in
[**`modules.conf`**](modules.conf), and that file's tier column is the only
thing that decides how you are asked about it. **To change your mind about
something, move its line** — there is no code to edit.

| Tier | Asked how | What belongs there |
| --- | --- | --- |
| **necessary** | never — always installed | the substrate (git, curl, a compiler) **and** everything the core repos name |
| **core** | never — always installed | your config repos, and only those |
| **secondary** | checkbox list, **none pre-ticked**; unticking an installed one uninstalls it, after a confirm | extra applications |

`necessary` is not "things I happen to want" — it is the set whose absence
**breaks** something else. The i3 config binds keys to alacritty, firefox and
flameshot; both shell configs call yazi, lazygit and qalc (as `calc`); alacritty and i3 both render Nerd
Font glyphs. Those aren't preferences, so they aren't questions.

See the current contents with:

```bash
./setup.sh --list          # all three tiers, ✓ marking what is already installed
```

Or install one thing by name, with no lists at all:

```bash
./setup.sh only steam docker
```

## Reset: re-running `setup.sh`

There is no separate `reset.sh` — a second `./setup.sh` **is** the reset. It
restores every configuration file this repo owns from the repo's own copy, so a
machine you've been poking at for months goes back to the setup described here.

What it does *not* touch: your data. Bookmarks and history, SSH keys, shell
history, anything not in the list below. Every file it does replace is copied
next to itself first as `<name>.backup.<pid>`, so a reset is undoable by hand.

Config files come in three kinds, and the reset is only interesting for the second:

- **Managed** — the repo owns the content outright, and nothing else writes it:
  the yazi `tmux-run` helper and plugin, the colour-emoji fontconfig rule, the
  LightDM greeter settings. Both scripts keep these matching the repo, so a fix
  here reaches every machine at the next boot. Each config repo applies the same
  rule to its own files — Firefox's `user.js` and `userChrome.css` are managed by
  `~/.firefox`, not by anything here.
- **Seeded** — written once so a tool starts out configured, then **yours**:
  `~/.config/yazi/keymap.toml` and `theme.toml`, `~/.config/opencode/tui.json`,
  the default cursor `~/.icons/default/index.theme`. `./boot.sh` never rewrites
  one of these once it exists, so your edits survive every boot; `./setup.sh`
  puts the repo's version back, because that run is the one you asked for.
- **Created if missing** — the baseline a new machine has to have *at all*, and
  after that nobody's business but yours: `fonts.local`, `settings.local`,
  `aliases.local`, `~/.profile`'s `~/.local/bin` line, `~/.ssh/config`, git's
  `init.defaultBranch`, `~/.Xresources`.
  Written only when the file (or, for git, the key) is not there — so even the
  reset leaves what you have alone. See [baseline config](#baseline-config-05-defaults).

All three live in one helper (`config_write`, in `lib/common.sh`), so a module
just declares which kind a file is and both scripts do the rest.

## Core: the config repos

The **core** tier is exactly this — eight configs, each in **its own repo**, all
cloned together into `~/linux-configuration/` (list in
[`tools.conf`](tools.conf), tier in [`modules.conf`](modules.conf)):

| Tool | Repo | Cloned to | Reachable at |
| --- | --- | --- | --- |
| zsh | [`configuration-zsh`](https://github.com/Spuppateddu/configuration-zsh) | `~/linux-configuration/zsh` | `~/.zsh` |
| bash | [`configuration-bash`](https://github.com/Spuppateddu/configuration-bash) | `~/linux-configuration/bash` | `~/.bash` |
| vim | [`configuration-vim`](https://github.com/Spuppateddu/configuration-vim) | `~/linux-configuration/vim` | `~/.vim` |
| tmux | [`configuration-tmux`](https://github.com/Spuppateddu/configuration-tmux) | `~/linux-configuration/tmux` | `~/.tmuxrc` |
| temps | [`temperature-logger`](https://github.com/Spuppateddu/temperature-logger) | `~/linux-configuration/temperature-logger` | `~/.temps` |
| alacritty | [`configuration-alacritty`](https://github.com/Spuppateddu/configuration-alacritty) | `~/linux-configuration/alacritty` | `~/.alacritty` |
| i3 | [`configuration-i3`](https://github.com/Spuppateddu/configuration-i3) | `~/linux-configuration/i3` | `~/.i3rc` |
| firefox | [`configuration-firefox`](https://github.com/Spuppateddu/configuration-firefox) | `~/linux-configuration/firefox` | `~/.firefox` |
| chrome | [`configuration-chrome`](https://github.com/Spuppateddu/configuration-chrome) | `~/linux-configuration/chrome` | `~/.chrome` |
| brave | [`configuration-brave`](https://github.com/Spuppateddu/configuration-brave) | `~/linux-configuration/brave` | `~/.brave` |

`~/.firefox` is the *config repo*, not `~/.mozilla` — that one is Firefox's own
profile directory, which the repo writes into and must never be.

**zsh and bash are one slot, not two.** They are the two answers to the shell
question, so a normal machine has whichever one you picked. Both rows can end up
on disk — you changed your mind, or you want the other config there to read — and
that is fine: only the shell you picked owns your login shell, and
`basic/10-tools.sh` keeps it that way by passing `--no-login-shell` to the other
one's installer. Without that, both installers `chsh`, and every `./boot.sh`
would hand your login shell to whichever of them ran last. The answer lives in
`~/.cache/best-linux-environment/shell`; `./setup.sh` writes it, `./boot.sh`
reads it, and a machine that has never been asked reads as zsh, which is what
this repo installed before there was a choice.

Switching later is one command:

```bash
./setup.sh only bash-config    # or: only zsh-config
```

That wires the config, remembers the answer and `chsh`-es — naming a shell config
on the `only` path *is* the answer to the question there are no lists to ask it
in. Or just re-run `./setup.sh` and pick the other row.

The last column is a symlink to the third, and it is load-bearing rather than
cosmetic: the configs hardcode those paths. `~/.i3rc/config` names `~/.i3rc/`
some twenty times (picom, dunst, rofi, its own `scripts/`), `~/.zshrc` is a
single `source ~/.zsh/zshrc` (and `~/.bashrc` a single `source ~/.bash/bashrc`),
and vim reaches its vimrc through a runtimepath
containing `~/.vim` and nothing else. Keeping the old paths alive as symlinks is
what lets the repos move without a single config changing.

They are also why each tool's own `install.sh` is invoked *through* its `$HOME`
path: the installers resolve their location with `cd "$(dirname "$0")" && pwd`,
which is logical, so entering via `~/.vim` is what makes vim's own "am I at
`~/.vim`?" check pass.

### What the two shells look like

Same prompt, same aliases, same colours — the difference is what runs behind
them. zsh brings Oh My Zsh, autosuggestions and live syntax highlighting; bash
gets the same look with nothing third-party in the shell.

**bash** — `configuration-bash`, no framework:

![bash: the prompt and fastfetch in Alacritty](pictures/bash.png)

**zsh** — `configuration-zsh`, Oh My Zsh and the gnzh prompt:

![zsh: the two-line gnzh prompt and fastfetch in Alacritty](pictures/zsh.png)

### The two i3 layouts

i3 runs here as a normal desktop, not as a tiling WM: **every window floats** by
default, with a title bar you can grab. `configuration-i3` keeps the other mode
one keybinding away — `$mod+Control+space` tiles the whole desktop, and back.
A third one, `$mod+y`, is the **layer desktop**: one workspace per monitor, and
windows in layers 1-9 instead (`$mod+n` shows a layer, `$mod+Shift+n` sends the
window there). Every layer stays in sight, only the active one takes clicks.

Which one is home is `BLE_I3_DESKTOP=floating|tiling|layers` in `settings.local`.
The keybindings switch it for now; `b-apply` (or the next `setup.sh` or boot) puts
the mode from `settings.local` back. Comment the key out and only the
keybinding decides.

**Floating**, the default — windows overlap, the way a classic desktop behaves:

![i3 in floating mode: an Alacritty window floating over Firefox](pictures/i3_floating.png)

**Tiling** — every window takes a share of the screen and nothing overlaps:

![i3 in tiling mode: fastfetch, the temperature logger and Firefox sharing the screen](pictures/i3_tiling.png)

### How each config repo installs

**This repo does not know how to install any of them.** Each config repo ships
its own idempotent `install.sh` (deps, wiring, plugin install, live reload);
`basic/10-tools.sh` only clones/updates each repo and calls that script. A repo
that ships no installer but does ship an executable — `temperature-logger` and
its `temps` — names it in the fifth column of `tools.conf` and gets symlinked
into `~/.local/bin` instead.

Those installers are always handed `/dev/null` for stdin, never your terminal.
Every question they would ask is one `setup.sh` has already asked: vim's
language support arrives as `--languages=php,javascript,…` from the checkbox
list, and Firefox's add-ons as `--extensions=ublock-origin,vimium-c,…` from
another, rather than either stopping the run to ask. Chrome's and Brave's
extensions arrive the same way (`--extensions=vimium-c,bitwarden,…`), but their
list is asked only when you tick Google Chrome or Brave in the secondary list —
their config repos (`~/.chrome`, `~/.brave`) are not installed with the other core repos:
they follow their browser, and a browser you didn't tick gets nothing. That is also what makes
`boot.sh` incapable of hanging on a prompt nobody is there to answer.

Both flags are omitted on the `boot.sh` path, because that run asks nothing —
and each installer then falls back to what this machine last chose (for Firefox,
`~/.cache/firefox-config/extensions`) rather than to its own defaults. An
unattended boot must never re-enable an add-on you deliberately unticked.

There is one deliberate exception, and it is the only installer that ever gets
the terminal. On a machine where `~/.firefox` has never been cloned, `setup.sh`
cannot build the add-on list at all — the catalogue it reads arrives with the
clone, three sections later — so it says so and hands that one question to the
repo's own `install.sh`, which draws the identical list right after its clone.
That path is taken only when `setup.sh` reports it hit that case *and* there is a
terminal; `boot.sh` never sets it, so it still cannot hang.

## One file for every machine: `settings.local`

Everything you are meant to *choose* lives in **two git-ignored files at the
root of this repo**, and nothing else on the machine holds a copy you have to go
and find. You set a value once; this repo writes it into whichever config repo
needs it.

```bash
cp settings.local.example settings.local
touch aliases.local
$EDITOR settings.local
./setup.sh          # or ./boot.sh — and every boot re-applies it
```

You do not have to make them by hand: `basic/05-defaults.sh` puts both there on
the first run — `aliases.local` empty, `settings.local` from its `.example` — and its values are
**live, not commented out**. A fresh machine starts from a working base rather
than from a blank file it has to fill in before anything happens: an agent (the
one actually installed on that machine, picked at seed time), an agent folder,
an editor, and a rolled set of colours. Change what you
disagree with, comment out what you don't want.

A key added to `settings.local.example` later reaches your existing file too:
every `./setup.sh`, `b-apply` and boot appends the live keys your file lacks,
with their comments, under an `# Added by best-linux-environment` line. A key
you commented out counts as there, so it is never added back — that is how you
say no to one. Keys commented out in the example (your git name) are never added.

**`settings.local`** is `KEY=VALUE`, one per line. Quotes are optional — use
them for a value with a `#` in it. A bad value costs you that line and a warning,
never the run.

| Key | What it sets | Where it lands |
| --- | --- | --- |
| `BLE_PRIMARY_COLOR` | the **primary** colour (0-255 or `#rrggbb`): the focused window's border and title bar in i3, the current folder in the prompt, the block cursor in the terminal | `~/.zsh/zsh-ble.local`, `~/.bash/bash-ble.local` (the path); `~/.alacritty/colors.local.toml` → `[colors.cursor]`; `~/.i3rc/06-colors.local` → `client.focused`; also the current workspace and your own text on the top bar, `~/.i3rc/eww/focus.local.scss` → `.ws.focused`, the chip behind the window counter and your text, `.chip.first`, `.chip.second` (all the text on it takes `BLE_SECONDARY_COLOR`; on a monitor without the focus the two swap, `.unfocused .chip`), the volume bar's fill, `.volbar highlight` (striped past 100% and when muted), and the fill of the media progress bar under the title, `.pbar progress`; the border and picked row of rofi (`$mod+space`, power menu), `~/.i3rc/rofi/focus.local.rasi`; GTK menu hover, `~/.config/gtk-{3,4}.0/focus.local.css`; the notification frame, `~/.config/dunst/dunstrc.d/50-focus.local.conf`; and tmux's current tab, active pane border, list highlight (prefix+s/w, copy-mode) and session name while prefix is held, `~/.tmuxrc/colors.local.conf` → `window-status-current-format`, `pane-active-border-style`, `mode-style`, `status-left`; and the important thing in every other app — see [Two colours, two levels](#two-colours-two-levels) |
| `BLE_SECONDARY_COLOR` | the **secondary** colour (0-255 or `#rrggbb`): every other window's border and title bar in i3 (floating desktop only), `user@host` in the prompt | the same two shell files (`user@host`); `~/.i3rc/06-colors.local` → `client.unfocused`, `client.focused_inactive`; also rofi's prompt, `~/.i3rc/rofi/focus.local.rasi`; the frame of low notifications, `~/.config/dunst/dunstrc.d/50-focus.local.conf`; tmux's session name, `~/.tmuxrc/colors.local.conf` → `status-left`; and all the text on the chip behind the bar's window counter and your text, `~/.i3rc/eww/focus.local.scss` → `.bartext`, `.wincount .vis`, `.wincount .all`, `.chip.second .sep` (no neutral fallback: if the two colours don't read on each other, that's your pick); and the less important thing next to each one — see [Two colours, two levels](#two-colours-two-levels) |
| `BLE_I3_TITLEBAR` | `false` drops i3's title bar from every window, in both desktops, and keeps the border | `~/.i3rc/00-no-titlebar.local` → `border pixel` |
| `BLE_FIREFOX_TITLEBAR` | `false` drops the title bar Firefox draws above its own tabs | `~/.firefox/user.settings.local.js` → `browser.tabs.inTitlebar` |
| `BLE_I3_BAR` | which monitors get the top bar: `all` — one each — or `main`, the primary only with the other monitors' workspaces on it as cards | `~/.i3rc/eww/bar.local.conf` → `BAR_SCREENS` |
| `BLE_BAR_TEXT` | a text of your own on the top bar, right after the last workspace number; empty shows nothing | `~/.i3rc/eww/bar-text.local` |
| `BLE_I3_DESKTOP` | the i3 desktop each apply puts back: `floating`, `tiling` or `layers` (`$mod+Control+space` and `$mod+y` still switch it until then) | `~/.i3rc/scripts/desktop_mode.sh` → `90-tiling-mode.local` / `85-layer-mode.local` |
| `BLE_TERMINAL_OPACITY` | how see-through Alacritty is, `0` to `1` (`1` is solid); wins over the theme's opacity | `~/.alacritty/opacity.local.toml` |
| `BLE_TRACKPAD_SPEED` | how fast the pointer moves on every trackpad and touchpad, `-1` to `1` (`0` is libinput's default); live at once, and kept for the next login | `/etc/X11/xorg.conf.d/60-ble-trackpad-speed.conf` → `AccelSpeed`, plus `xinput` for the touchpads already plugged in |
| `BLE_IDLE_POWEROFF` | `false` stops and disables the [idle poweroff](#-idle-poweroff) timer; `true` (the default) turns it back on | `idle-poweroff.timer`, via `basic/25-idle-poweroff.sh` |
| `BLE_BROWSER_CLEAN_DAYS` | every how many days the [browser clean](#-browser-clean) empties the browsers you ticked in `./setup.sh`; a whole number, `7` when not set | `~/.cache/best-linux-environment/browser-clean`, read by `b-browser-clean run` at boot |
| `BLE_EDITOR` | `$EDITOR` and `$VISUAL` | both shells, and git's `core.editor` |
| `BLE_GIT_NAME` / `BLE_GIT_EMAIL` | your commit identity, said once for every machine | `git config --global` |

**Aliases** are shell code, not `KEY=VALUE`, so they get two files of their own:

- **`aliases`** — tracked in git: the aliases **every** machine gets (`b-temp`,
  `fn`, `home`, `b-setup` to run `./setup.sh` from any folder). Edit it here and push; the next shell on each machine has it.
- **`aliases.local`** — git-ignored, empty on a new machine, no comments: this
  machine's own aliases (ssh hosts, local paths). Loaded after `aliases`, so it wins.

This repo is the one place for an alias: `~/.bashrc` gets a line that says so, for
whoever (or whichever agent) opens it next. Both shells source `aliases` and copy
`aliases.local` **verbatim**, so both must be shell they both understand: plain
`alias name="…"` and POSIX functions.
Anything zsh-only or bash-only belongs in `~/.zsh/zsh-alias.local` or
`~/.bash/bash-alias.local`, which stay per-machine. Before it is copied anywhere
it is checked with `bash -n`: this file ends up sourced by every new shell, and a
missing quote in it would mean no shell on the machine has a prompt. If it does
not parse, the run says so and **leaves the shell files exactly as they are** —
the copy already on disk is the last one that worked.

`basic/95-settings.sh` applies both, before `99-font-sizes` in a `setup.sh` run
and after the pull in a `boot.sh` one. Nothing can push a new prompt into a shell
that already exists, so open a new terminal; i3 is reloaded for you.

Just edited `settings.local`, `aliases.local` or `fonts.local`? Type
**`b-apply`**: it re-applies all three (idle poweroff, settings, font sizes), then
re-loads the result into the shell you are typing in — no full `setup.sh`, no
pull, no new terminal. An alias you deleted stays in that one shell until it
closes. Idle poweroff asks for sudo only when its timer has to change, the trackpad
speed only when its value does.

### Your colours, rolled once

`settings.local` holds **two colours**, primary and secondary, and every surface
takes one of them. Leave one out and the first run **rolls it for you** and
writes it back into `settings.local`, with the colour's name and what it paints
in a comment beside it:

```
# Rolled by best-linux-environment on 2026-08-25, once. Delete a line below to get a
# new one; edit it to keep the colour for good (0-255
# or #rrggbb; the two must differ).
BLE_PRIMARY_COLOR=79      # teal — primary: the focused window, the selection and current match, the path in the prompt, the cursor
BLE_SECONDARY_COLOR=172   # orange — secondary: the unfocused windows, the other matches, user@host in the prompt
```

The five keys older versions used (`BLE_PROMPT_COLOR_USER`, `BLE_PROMPT_COLOR_PATH`,
`BLE_CURSOR_COLOR`, `BLE_I3_BORDER_COLOR`, `BLE_I3_UNFOCUSED_COLOR`) are no longer
read: a run warns about each such line and skips it. Delete them and set the two.

Written back down, so each is rolled **once** and never again: a desktop that
changed colour every time you installed something would be a bug, not a feature.
Every PC ends up with its own set, which is the point — a glance at the prompt,
the cursor or the window you are typing in tells you which machine you are on.

Two keys, one palette of twenty xterm-256 colours across six families:

| Key | What it paints | How you see it |
| --- | --- | --- |
| `BLE_PRIMARY_COLOR` | i3's focused window: border, title bar, split indicator; the current workspace on the top bar; tmux's current tab, active pane and list highlight; the current folder in the prompt; the block cursor in Alacritty; and the important thing in every other app | the **focused** class; the focused workspace tile; the current tab, the active pane border, the picked row of prefix+s/w, the bottom-left label while prefix is held; the cursor survives `$mod+Shift+t` — see below |
| `BLE_SECONDARY_COLOR` | every other i3 window: border, title bar, split indicator; tmux's session name; `user@host` in the prompt; and the less important thing next to each one | the **unfocused** and **focused_inactive** classes, in a different hue from the focused one, so "which window has the keyboard" reads at a glance. Floating desktop only: in tiling mode `90-tiling-mode.local` greys them back, so only the focused window is coloured |

The two can never come out the same. They cannot even come out the same *hue*:
the roll refuses a second colour whose nearest ANSI colour matches the first, so
you never get two greens two shades apart — the focused window has to stand out
from the rest, and `user@host` from the path. Delete a line to roll that one
again; set it by hand to keep it.

A server rolls both too. It has no i3, but the two colours also paint tmux and
the prompt, and those run on every machine.

**Any colour, not only the 256.** A colour you set by hand can be an xterm
number (0-255) or an exact `#rrggbb`, such as `BLE_PRIMARY_COLOR=#0f3d7c`.
i3, tmux, the Alacritty cursor and the cursor sent over SSH take the hex as it
is. The prompt takes it exactly where the terminal says it can show 24-bit
colour (`COLORTERM=truecolor`, which Alacritty sets); anywhere else — ssh does
not pass `COLORTERM` on — it shows the nearest of the 256 colours, and on an
8-colour terminal the nearest of those. A roll still picks from the twenty
numbers, and the two still must differ in hue: a hex is compared by its
nearest ANSI colour, the same way a number is.

**Rolling them all again.** `./setup.sh` asks, once it has something to keep:
*keep them* (the default) or *roll them all again*. The second answer deletes
every colour line from `settings.local` — the ones you set by hand too — and the
same run rolls two new ones and writes them back. Nothing else in the file is
touched. Either way the run ends by listing both, swatch and name, under
**4/4 Result**.

The title-bar text picks itself from the colour under it: white on a dark
colour, near-black on a light one. So a number you set by hand outside the
palette — a `17` navy, a `236` grey — still gets a title you can read.

**The cursor and the theme toggle.** `$mod+Shift+t` runs
`~/.i3rc/scripts/theme.sh`, which rewrites `~/.cache/alacritty-theme.toml` from
scratch every time — cursor colour included. So `colors.local.toml` is listed
**after** it in `~/.alacritty/alacritty.toml`'s `import`, where the later import
wins. The toggle keeps owning dark and light; your rolled cursor colour rides
over both. That import line lives in the Alacritty repo, and `95-settings.sh`
warns instead of writing the file when it is missing — one owner per file.

**The i3 window colours** go to `~/.i3rc/06-colors.local`, picked up by that
repo's `include ~/.i3rc/*.local`. `06-` sorts after the `05-` files and before
`config.local`, so a `client.focused` or `client.unfocused` line you put in
`config.local` by hand still wins — and the run tells you when there is one,
because otherwise `settings.local` looks broken.

Both shells get the same pair and the same shape they had before. zsh keeps the
two-line `gnzh` prompt Oh My Zsh draws — the git branch, the virtualenv, the
return code, all of it — and only `%n@%m` and `%~` change colour. bash keeps
stock `user@host:path$` and its window title. Two things stay red whatever the
roll said, because they are warnings rather than style: **root**, and a **host
you reached over SSH**. On a terminal with no 256-colour palette both fall back
to the nearest of the eight ANSI colours.

### Two colours, two levels

The two colours mean the same thing in every app: `BLE_PRIMARY_COLOR`
(**primary**) marks the important thing — focus, the selection, the current
match, the active row or tab; `BLE_SECONDARY_COLOR` (**secondary**) marks
the less important thing beside it. Text on either picks itself: white on a
dark colour, near-black on a light one.

| App | Primary | Secondary | Written to |
|---|---|---|---|
| Vim | the selection, the current search match | the other matches | `~/.vim/focus.local.vim`, sourced by `colorscheme.vim` |
| Firefox | selected text, the current find match | the other matches of Highlight All | `~/.firefox/user.settings.local.js` → `ui.highlight`, `ui.textSelectAttention*`, `ui.textHighlight*` (restart Firefox) |
| Vimium C (Firefox, Chrome, Brave) | the link hints of `f` / `F`, the matches of its find (`/`) | — | `vimium-c-colors.local.css` in `~/.firefox`, `~/.chrome`, `~/.brave`; each browser's install writes it into Vimium C's own settings, the installed copy included, while the browser is closed |
| GTK apps | selected rows and text, menu hover | a row under the mouse | `~/.config/gtk-{3,4}.0/focus.local.css` |
| Yazi | the hovered row, the open tab | the hovered row of the parent and preview columns | a marked block at the end of `~/.config/yazi/theme.toml` (55-yazi keeps it) |
| fzf | the picked row, the pointer | the matched letters, the prompt | `FZF_DEFAULT_OPTS` in the shell file |
| lazygit | the active panel's border | the border while you search | `~/.config/lazygit/focus.local.yml`, via `LG_CONFIG_FILE` in the shell file |
| ncmpcpp | the part of the song played | the rest of the bar | `~/.ncmpcpp/config` (the i3 repo leaves these two keys out: ncmpcpp refuses one set twice) |
| Flameshot | the capture frame and its buttons | the picked tool | `uiColor`, `contrastUiColor` in `~/.config/flameshot/flameshot.ini` — the only two keys touched |
| Lock screen | a ring round the well i3lock types in | — | `~/.config/b-lock/focus.local`, read by `b-lock` |
| Login screen | the password field, its selection, the Log In button | — | `/usr/share/themes/BLE-Retro/gtk-3.0/focus.local.css` (needs sudo, so `./setup.sh` and not a boot) |

Lazygit's selected line keeps its own colour on purpose: lazygit has no setting
for the text on it, so a light colour there would hide the text.

### The title bars

Two bars can sit above a window on this desktop: the one **i3** draws, and the
one the **app** draws itself. A Firefox window had both. Each has a key, and
both take `true` or `false` (`yes`/`no`, `on`/`off` and `1`/`0` are read too):

| Key | `false` means | What you lose |
| --- | --- | --- |
| `BLE_I3_TITLEBAR` | every window keeps its border but loses the bar with the window name in it — 3px wide, 4px on the focused window, in both desktops | the bar you grab to move a floating window. `$mod`+left-drag still moves it, and the border is still the mouse resize handle |
| `BLE_FIREFOX_TITLEBAR` | Firefox puts its tabs up in the title bar instead of drawing a strip above them — its own way of having no title bar | nothing; restart Firefox to see it |

Leave a key out and the app keeps whatever its own repo ships — title bars on.

`BLE_I3_TITLEBAR=false` writes `~/.i3rc/00-no-titlebar.local`, which turns
`config`'s `border normal 3` into `border pixel 3`: same width, no bar. The name
puts it **first** of all the `.local` files, so `00-tiling-border.local`, the
per-app `pixel 1` files and `config.local` are all still read after it. The
file's *presence* is also the flag the i3 repo's own `desktop_mode.sh` reads —
that is what keeps the tiling desktop's own 3px border *and* drops its
titles, on every switch, without either repo hard-coding the other's answer.
Windows already open are swapped over too, because an i3 rule only fires when a
window is mapped; a per-app border is left alone, matched on its width.

`BLE_FIREFOX_TITLEBAR` lands in `~/.firefox/user.settings.local.js`, a second
git-ignored prefs file that repo's `install.sh` appends to `user.js` after
`user.local.js` — the sizes from `fonts.local` in one file, the choices from
`settings.local` in the other, one owner each. Changing it re-runs that repo's
installer so the pref reaches the profile.

### The top bar, on one monitor or on all of them

`BLE_I3_BAR` says which monitors get the bar across the top of the screen:

| Value | What you get |
| --- | --- |
| `all` | one bar per monitor, each showing that monitor's own workspaces, its own clock popup and its own tray |
| `main` | the primary monitor only. The other monitors' workspaces ride on it as small cards with a monitor glyph, so you still see them |

`both` is read as `all` and `primary` as `main`. Leave the key out and the i3
repo decides, which is one bar per monitor.

It lands in `~/.i3rc/eww/bar.local.conf`, a git-ignored one-liner
(`BAR_SCREENS=all`) — **not** a `*.local` i3 include like the keys above it. The
bar is [eww](https://github.com/elkowar/eww), a program of its own, so no i3
reload can move it: the file is read by that repo's `scripts/eww_lib.sh`, and
changing the key re-runs its `scripts/launch_eww.sh` to re-open the bars where
they now belong.

### It never edits the config repos

Same rule as the font sizes below, for the same reason: every value is written
into a **separate override file** the config loads *last*, never into the repo
file it belongs beside. The clones in `~/linux-configuration/` stay clean, so
`git pull --ff-only` keeps working on every boot.

| Surface | Override this repo writes | How it is loaded |
| --- | --- | --- |
| zsh | `~/.zsh/zsh-ble.local` | one line appended to `~/.zshrc`, after the config repo's own |
| bash | `~/.bash/bash-ble.local` | one line appended to `~/.bashrc`, after the config repo's own |
| i3 | `~/.i3rc/06-colors.local`, `00-no-titlebar.local` | the existing `include ~/.i3rc/*.local` |
| eww (the top bar) | `~/.i3rc/eww/bar.local.conf` | read by that repo's `scripts/eww_lib.sh` when it opens the bars |
| Firefox | `~/.firefox/user.settings.local.js` | appended to `user.js` by that repo's `install.sh` |

The shells are wired through `~/.zshrc` / `~/.bashrc` rather than through the
config repo's alias file, because **last** is the only place a prompt can be set
from: bash sets `PS1` at the very end of its own rc, and Oh My Zsh's theme sets
`PROMPT` at the end of zsh's. Being last is also why an alias in `aliases` or `aliases.local`
beats one with the same name in `~/.bash/bash-alias.local` — deliberate: this is
the file you edit when you want *every* machine to change.

The i3 files sort **before** `config.local`, which i3's `include ~/.i3rc/*.local`
reads after them. A colour you put in `config.local` by hand therefore still wins
— and because that silently ignores `settings.local`, the run warns you and names
the line to delete.

Every generated `.local` this repo drops into `~/.i3rc/` follows the same rule,
and the numbers are the whole ordering contract: `00-no-titlebar.local`,
`06-colors.local`, `07-image-viewer.local` and `08-video-player.local` are read after `config`, so a
`for_window` in one of them overrides the catch-all that floats and borders
every window; `config.local` is read after all four, so a hand-written line
there still wins; and `90-tiling-mode.local` — written by the i3 repo's own
`desktop_mode.sh`, not by anything here — sorts last of all, which is what lets
the tiling desktop undo the floating rules without any of these files knowing,
and grey the unfocused windows over `06-colors.local` the same way.
The same script's `00-tiling-border.local` (the tiled border width) sorts
first of all for the mirror reason: every per-app border above still beats it —
bar `00-no-titlebar.local`, which is named to sort before *that* one, so the
tiled border keeps its own width and only the title bar goes.

## Font sizes per machine: `fonts.local`

The config repos are shared by every PC, and every PC has a different screen. So
the one thing that is *not* shared is the sizes: they live in **`fonts.local`**,
a git-ignored file at the root of this repo, and nothing else on the machine
holds a size you are meant to edit.

```bash
cp fonts.local.example fonts.local
$EDITOR fonts.local
./setup.sh          # or ./boot.sh — and every boot re-applies it
```

Every line is commented out and shows the size its config repo ships. Uncomment
one to override that surface; delete it again and the repo's own size comes
back. Sizes are points, as the app spells them, bar the three marked px:

| Key | What it sizes |
| --- | --- |
| `BLE_SIZE_TERMINAL` | Alacritty — so bash, zsh, vim, tmux, lazygit, yazi |
| `BLE_SIZE_I3` | i3 window titles |
| `BLE_SIZE_BAR` | the eww bar across the top (px; icons follow at +4) |
| `BLE_SIZE_ROFI` | the launcher (`$mod+space`) and the power menu |
| `BLE_SIZE_DUNST` | notifications |
| `BLE_SIZE_GTK` | GTK apps, their menus, and the LightDM login screen |
| `BLE_SIZE_FIREFOX_PAGE` | page text (px; code blocks follow at +1) |
| `BLE_SIZE_FIREFOX_UI` | Firefox's own bar — tabs, URL bar, menus (px) |

`basic/99-font-sizes.sh` applies them, last in a `setup.sh` run and after the
pull in a `boot.sh` one, then reloads i3, the bar and dunst if any of them moved.
Alacritty re-reads its own config; GTK apps and Firefox need a restart.

### It never edits the config repos

A size is written into a **separate override file** that the app reads *last* —
never into the repo file it belongs beside. That is the whole point: the clones
in `~/linux-configuration/` stay clean, so `git pull --ff-only` keeps working on
every boot. Each config repo carries the one line that loads its override, and
this repo warns rather than adds it if that line is missing:

| Surface | Override this repo writes | How the config repo loads it |
| --- | --- | --- |
| Alacritty | `~/.alacritty/size.local.toml` | last `import` in `alacritty.toml` |
| i3 | `~/.i3rc/05-fontsize.local` | the existing `include ~/.i3rc/*.local` |
| eww bar | `~/.i3rc/eww/size.local.scss` | `@import` at the foot of `eww.scss` |
| rofi | `~/.i3rc/rofi/size.local.rasi` | `@import` at the foot of both themes |
| dunst | `~/.i3rc/dunst/size.local.conf` | a second `-config` on dunst's line |
| GTK | `~/.config/gtk-{3,4}.0/size.local.css` | `@import` at the top of `gtk.css` |
| Firefox prefs | `~/.firefox/user.local.js` | appended to `user.js` by its installer |
| Firefox UI | `~/.firefox/chrome/userChrome.local.css` | `@import`, read as a CSS variable |

Two details that are not obvious. In Alacritty the **importing** file wins, so
the size cannot sit in `alacritty.toml` at all — the repo's own default is in
`size.toml`, and yours imports after it. And GTK resolves a relative `@import`
beside the **symlink** it loaded, not beside the real file, which is why the GTK
override is written into `~/.config` rather than into the i3 repo.

The login screen and GTK2 have no repo of their own: `basic/50-fonts-cursor.sh`
reads `BLE_SIZE_GTK` straight from `lib/fonts.sh` and writes them itself.

## Auto-update at boot

`setup.sh` offers a `@reboot` cron the first time it runs. If you accept, every
boot runs `./boot.sh`, which:

1. `git pull`s **this repo** (and re-execs itself if it changed), then
   **empties the browsers you ticked** if their days have passed
   (`b-browser-clean run`, see [Browser clean](#-browser-clean)) — first, before
   the slow pulls, because an open browser is skipped;
2. `git pull`s each **cloned** config repo and re-runs the `install.sh` it ships,
   so a config you pushed from another machine is applied here;
3. re-applies **`settings.local`** and **`aliases.local`** (your colours, your shared aliases) and then **`fonts.local`**,
   reloading i3, the bar and dunst if anything moved;
4. **reloads what is running** — `i3-msg reload`, `tmux source-file` on every
   running server, `fc-cache`, `xrdb -merge`;
5. refreshes the binaries apt doesn't manage for us — **yazi**/`ya`, **fzf**,
   **lazygit** (only a `~/.local/bin` copy; an apt one belongs to apt) and
   **opencode** (`opencode upgrade`) — each behind a release-tag check, so a run
   with nothing new downloads nothing — and **Playwright's Firefox build**, when
   `playwright-mcp` is installed, so it keeps matching the server's `@latest`.
   Other secondary apps are **not** in this list,
   so the `~/.local/bin` **lazydocker** binary is never bumped here:
   `bash advanced/lazydocker.sh --upgrade`;
6. logs to `~/.cache/best-linux-environment/boot.log`, trimmed to the last
   512 KiB at the start of each run so it can't grow without bound.

It **installs nothing new and asks nothing**. A repo you didn't tick is not
cloned; a config file you were meant to make yours is not rewritten. A boot can
move this machine forward — it can never reset it, and it can never decide
something for you. That is `setup.sh`'s job, always.

One honest limit on step 4: at boot there are no shells running yet, and nothing
can `source` a file into a shell that already exists anyway. A new `zshrc` or
`bashrc` applies to the next terminal you open. Steps 2, 3 and 4 are the parts that *can* be made to
take effect immediately, and they are — which is also why running `./boot.sh` by
hand is the quickest way to apply a config change you just pushed.

Cron runs have no terminal, so anything needing `sudo` (a new apt package) is
skipped with a warning — run `./setup.sh` from a terminal to pick those up.
If you skip the cron, run `./boot.sh` by hand, or re-run `./setup.sh` to be
offered it again.

## Updates

Out of the box, Ubuntu **does** update itself, but only part of the way: the
daily `unattended-upgrades` run installs **security fixes only**. Normal bug-fix
updates (the `-updates` pocket) wait for you, which is why `apt list
--upgradable` slowly fills up. The careful default is on purpose: an update can
restart a service or replace a library under a running program, and a run with
nobody watching has nobody to answer a question.

Three pieces here, each optional to use:

| | What it does | When |
| --- | --- | --- |
| `b-update` | asks the sudo password once, then says yes to everything: `apt update` → `full-upgrade` → `autoremove --purge` → `snap refresh` → `flatpak update` → firmware (`fwupdmgr refresh` + `update`) | when you type it |
| `auto-updates` *(secondary)* | adds `${distro_id}:${distro_codename}-updates` to unattended-upgrades' list, so bug fixes go in automatically too | every day, by Ubuntu's own `apt-daily-upgrade.timer` |
| the count | `b-update --count`, shown in the bars below; hidden at 0 | always |

**Why not `apt upgrade` in `./boot.sh`?** A boot runs with no terminal, so it
would need passwordless sudo, and it would be deciding something for you — the
one thing `boot.sh` never does. `auto-updates` uses the system's own tool
instead: it already handles the apt lock, logs to
`/var/log/unattended-upgrades/`, survives a run that is cut off, and never
reboots the machine.

**Firmware is installed only when you run `b-update`.** It goes last (BIOS,
the Secure Boot block list, disks, docks…) and, like the rest, without asking:
nothing reboots, and at the end it says if a reboot is needed to apply it. A
BIOS update cut off by a power loss can brick a PC, so keep a laptop on power
while you run it (fwupd itself refuses a BIOS update on a low battery). A Secure
Boot list update can stop an old USB stick or second system from booting.
apt keeps your own version when a package wants to change a config file you
edited. What *is* automatic is
Ubuntu's own `fwupd-refresh.timer`, which checks for new firmware twice a day
and shows the "firmware update available" notification. A firmware problem
(LVFS down, a device that refuses) is a yellow warning, not a failed run.

**The count** is what `apt full-upgrade` would install right now — a
simulation, no root needed. It can be lower than `apt list --upgradable`: that
list also shows **phased** updates, which Ubuntu sends to only some machines
at first and apt holds back here for now. The number is cached in
`~/.cache/b-update/count` and recomputed only when the package lists
(`apt update`) or the installed packages (an upgrade) are newer than the cache,
so the bars can ask every few seconds for free. It shows:

- **at the desk** — in the i3 top bar (the i3 config repo's `eww.yuck`), before
  the network icon. A click opens a terminal running `b-update`;
- **over ssh** — in the tmux status line of the machine you logged into (the
  tmux config repo's `scripts/updates.sh`). Each tmux client decides for itself
  from its own environment, so the same session shows it to the ssh client and
  not to the terminal at the desk, where the i3 bar already has it.

Both read `~/.local/bin/b-update`; on a machine without it they show nothing.

## Desktop vs server

`setup.sh` detects up front whether the host is an **Ubuntu desktop** or a
**server**. Every `modules.conf` line whose scope is `gui` is then dropped as the
manifest loads, so on a server those entries are never listed, never installed
and never reported missing — i3 and alacritty, the Nerd Font + cursor, LightDM,
Flameshot, Firefox, ARandR, and every graphical secondary app. CLI entries (your
shell, vim, tmux, temps, lazygit, yazi, ssh, opencode, docker, lazydocker) still
appear and still install — the shell question is asked on a server too.

Detection order: `BLE_PROFILE` env override → the **install-type metapackage**
(`ubuntu-desktop`/`ubuntu-desktop-minimal` vs `ubuntu-server`) → a live
`DISPLAY`/Wayland session → systemd default target (`graphical.target` vs
`multi-user.target`) → leftover desktop/X packages.

The metapackage comes first because it is the one signal this repo can't
pollute: the moment it installs lightdm + i3, a server starts looking like a
desktop by every other test. Force it either way:

```bash
BLE_PROFILE=server  ./setup.sh   # treat as headless — no GUI
BLE_PROFILE=desktop ./setup.sh   # force the full graphical set
BLE_PROFILE=minimal ./setup.sh   # a server with less on it (below)
```

### The minimal profile

`minimal` is the server profile with fewer apps to choose from. Every line whose
scope is `full` is dropped too. Today no line has that scope, so `minimal` lists
the same apps as a server, Chrome included.

Nothing can detect it, so you choose it once with `BLE_PROFILE=minimal
./setup.sh`. It is written to `~/.cache/best-linux-environment/profile`, so a
plain `./setup.sh` and every boot keep it. Running with `BLE_PROFILE=server`,
`desktop` or `auto` forgets it. An app that is already installed and has scope
`full` is not removed when you switch: it just leaves the list.

GUI modules also self-skip via `require_desktop` in `lib/common.sh`, and config
repos are tagged desktop-only with a `gui` scope in
[`tools.conf`](tools.conf) as well as in `modules.conf`.

## What the `necessary` tier installs

The modules under `basic/`, named by `modules.conf`. Order matters and the
manifest's order is the install order — the substrate exists before the config
repos install into it, and fonts before the tools that render them. Items marked
**(desktop)** are dropped on a server.

1. **the apt substrate** — `git curl wget unzip xz-utils ca-certificates gnupg
   build-essential pkg-config zsh cron software-properties-common
   openssh-client`, all in one `apt-get` call, before anything else runs.
2. **`05-defaults`** — the **baseline config files**, each created only when it
   isn't there. Nothing here is ever rewritten, not even by the reset, so this
   module is safe to run on a machine you have configured by hand — see
   [baseline config](#baseline-config-05-defaults) for the list and the reasoning.
3. **`07-swap`** — a **swap file** on every machine, never asked: half the RAM,
   rounded **up** to a standard size (**2, 4, 6 or 8 GB**; RAM is rounded up to a
   whole GB first). Missing → `/swap.img` is created and added to `/etc/fstab`.
   Smaller than the target (under 90%) → grown **live**, no reboot: a temporary
   swap file takes what is in use, the old file goes off and is replaced, then
   the temporary one goes. Never shrunk; never more than a quarter of the free
   disk. Swap partitions only get a warning, zram does not count, containers are
   skipped. Runs from `./setup.sh` (`b-setup`), not at boot: it needs sudo.
4. **`10-tools`** — invoked once per config repo `setup.sh` decided on: clone or
   pull it, symlink it to its hidden `$HOME` folder, and run **its own**
   `install.sh`. `alacritty` and `i3` are desktop-only. Config-only repos
   (alacritty ships just a `.toml`, no installer) are cloned here; their package
   + linking is owned by a module below.
5. **`20-ssh`** — the SSH **client** half: `openssh-client`, for connecting
   *out*. It opens no port and listens for nothing, which is why it is
   `necessary` and never asked about — the server half is a separate
   `secondary` entry (see below). It also generates a default passphrase-less
   `~/.ssh/id_ed25519` if none exists; an existing key is never touched. Add a
   passphrase later with `ssh-keygen -p -f ~/.ssh/id_ed25519`.
   **Password logins are left on**, as Ubuntu ships them: the key minted above
   is for connecting **out** and authorizes nothing **in**, so turning them off
   would leave a host reachable only from machines that ran `ssh-copy-id`.
6. **`25-idle-poweroff`** — the root **systemd timer that powers the machine off
   once nobody is using it**: an hour at an unlocked desktop, ten minutes with
   the screen locked or with no screen at all. Never while somebody is connected
   over ssh, media is playing, or a coding agent or tmux job is still printing.
   Installs `b-idle` into `~/.local/bin` as a script, so both shells get it from
   one file, and masks `autosuspend` if it finds it — two things that can power
   the machine off is one too many. Needs root; without it only `b-idle` lands,
   with a warning. See [Idle poweroff](#-idle-poweroff).
7. **`26-update`** — **`b-update`**, linked into `~/.local/bin`: updates
   everything **now**, in one command — `sudo apt update`, `apt full-upgrade`
   (`full-`, so an update that needs a new package, like a kernel, is not left
   behind), `apt autoremove --purge`, then `snap refresh` and `flatpak update`
   when they are installed, then firmware with `fwupdmgr`. It asks the sudo
   password once at the start and then says yes to everything. It
   stops at the first package step that fails and says when a reboot is needed. `b-update --count` changes
   nothing: it prints how many updates are waiting, for the bars. See
   [Updates](#updates).
   On a PC with the NVIDIA guard (next item but one), after `autoremove` it also
   installs the newest kernel's NVIDIA module by name when the upgrade left it out.
8. **`27-browser-clean`** *(desktop)* — **`b-browser-clean`**, linked into
   `~/.local/bin`: every `BLE_BROWSER_CLEAN_DAYS` days (7), at boot, it empties
   the browsers you ticked in `./setup.sh` — history, cookies, cache, site data,
   permissions, open tabs — and keeps passwords, cards, addresses, bookmarks,
   extensions and settings. Installs nothing. See
   [Browser clean](#-browser-clean).
8b. **`28-nvidia-guard`** — only on a PC with an **NVIDIA card**; elsewhere it
   installs nothing (and removes the hook if an old run left it). Ubuntu ships a
   new kernel and its prebuilt NVIDIA module (`linux-modules-nvidia-<driver>-<kernel>`)
   as separate packages, and the kernel can come first. Booting it means no NVIDIA
   driver: a 1024x768 screen, no CUDA, and a compositor that draws nothing that
   changes, so the keyboard looks dead (romolo and imperius, more than once).
   This module installs `/usr/local/sbin/ble-nvidia-guard` and an apt hook
   (`/etc/apt/apt.conf.d/53ble-nvidia-guard`, `DPkg::Post-Invoke`) that runs it
   after **every** apt run — `apt`, `b-update`, unattended-upgrades alike. When the
   newest kernel has no `nvidia.ko`, it writes `/etc/default/grub.d/99-ble-nvidia-guard.cfg`
   (`GRUB_DEFAULT` = the newest kernel that has one) and runs `update-grub`; when a
   later update brings the module, it removes that file and GRUB boots the newest
   kernel again. `/etc/default/grub` itself is never edited. `ble-nvidia-guard --status`
   says which kernel boots and why. Needs root; a run with no terminal skips it.
9. **`30-lightdm`** *(desktop)* — [LightDM](https://github.com/canonical/lightdm)
   + GTK greeter, made the **default** display manager (replacing GDM3). GDM3's
   session picker is a hard-to-find cog that on some builds never surfaces the
   i3 xsession; the LightDM greeter shows a session dropdown on the login form,
   so choosing **i3** is one click. Switch is preseeded via debconf (no
   interactive `dpkg-reconfigure`) and applies at the next reboot.
10. **`40-lazygit`** — [lazygit](https://github.com/jesseduffield/lazygit) git
   TUI. Prefers apt (26.04 ships a recent build); falls back to the latest
   prebuilt binary from GitHub (→ `~/.local/bin`) on releases without a package.
   `./boot.sh` bumps that fallback copy to the newest release — an apt-managed
   one is left to apt, since shadowing it with a download would quietly take it
   out of the system's hands. Installed **because git is**: the module skips
   itself when `git` isn't there (see
   [git → lazygit](#paired-tools-git--lazygit-docker--lazydocker)).
11. **`45-glow`** — [glow](https://github.com/charmbracelet/glow), markdown in
   the terminal, from apt, plus **`mdv`** (`glow/mdv` → `~/.local/bin`). glow alone
   sticks the text to the left edge and stops at 120 columns; `mdv file.md` opens
   it full screen in glow's pager, in a 100-column block (`MDV_WIDTH`) that grows
   to fit the widest table and is **centered** with the style's left margin.
   `mdv -t` uses glow's TUI instead. The styles in `glow/styles/` (glow's own dark
   and light, and a **gruvbox** one) land in `~/.config/glow/styles/`; gruvbox is
   the default for both `mdv` (`MDV_STYLE` picks another) and plain `glow`, through
   `~/.config/glow/glow.yml`. `./setup.sh` rewrites that file, `./boot.sh` never
   does. Files are copied only when they differ.
12. **`50-fonts-cursor`** *(desktop)* — cross-cutting **fonts + macOS cursor**,
   owned here so the per-tool repos stay light. **One family for the whole
   machine: Cascadia Code NF.** Microsoft's programming face — a 0.586 em
   advance, a tall 0.518 em x-height, and four real faces (Regular, Bold,
   Italic, Bold Italic), so bold-as-emphasis stays bold — in upstream's **NF**
   build, which is the same face with the Nerd Fonts icon range patched in. That
   one detail is what lets the desktop stop at a single font: the i3 bar's
   battery, wifi and volume glyphs come out of the same file as the text around
   them, with nothing sitting behind it. Fetched from **upstream's own release**
   (pinned at `2407.24`), and from it the four **static** TTFs, not the variable
   build — only the statics report `style=Bold`/`Italic`, which is how
   `alacritty.toml` names them. The install is *exclusive*: it **deletes every
   other font this user had installed** (`~/.local/share/fonts`, `~/.fonts` —
   never `/usr/share/fonts`, which stays as the CJK/emoji/symbol fallback), then
   points fontconfig, gsettings and GTK2 at Cascadia, so `serif`, `sans-serif`,
   `monospace` and any concrete family a program names all resolve to it. Glyphs
   it doesn't have still fall through to the font that does. GTK3/4 come from
   `~/.i3rc`'s own `settings.ini`. The family is fixed; the **sizes** are not —
   the greeter and GTK2 take theirs from `BLE_SIZE_GTK`, see
   [`fonts.local`](#font-sizes-per-machine-fontslocal).
13. **`52-alacritty`** *(desktop)* — the **Alacritty** terminal, apt package only.
   The config repo (`~/.alacritty`) ships its own `install.sh`, run by
   `10-tools`, and that is what links `alacritty.toml` into
   `~/.config/alacritty/` — where Alacritty actually reads it — and the symbol
   fallback rule into `~/.config/fontconfig/conf.d/`. This module keeps the
   package so the terminal exists even when that tool was skipped in the menu.
14. **`55-yazi`** — [Yazi](https://github.com/sxyazi/yazi) TUI file manager
   (prebuilt binary → `~/.local/bin`) with in-terminal image/video/PDF preview.
   Alacritty has no graphics protocol, so preview goes through **ueberzugpp**
   (installed as a `.deb` from its OBS repo) plus `ffmpegthumbnailer`/`poppler`.
   yazi auto-detects ueberzugpp, so *preview* needs no configuring — but the
   module does write `~/.config/yazi/yazi.toml` for the git-status fetchers
   (migrating a pre-26.1.22 fetcher block in place, keeping a `.bak`), along
   with `theme.toml`, `keymap.toml` and `init.lua` — `theme.toml` and
   `keymap.toml` are **seeded**, so they are yours after the first write and
   only `./setup.sh` resets them. `./boot.sh` moves the yazi and fzf
   binaries, and `ya pkg upgrade`s the flavor and plugins. Runs after the Nerd
   Font so its icons render. Ships the **gruvbox-dark** flavor (`ya pkg add
   bennyyip/gruvbox-dark`) wired in `~/.config/yazi/theme.toml`. Also installs
   **zoxide** (apt) and the latest **fzf** binary (→ `~/.local/bin`) for the
   `z`/`Z` bindings — apt's fzf 0.44 renders the picker blank under yazi.
   The two `ya pkg add` calls need the network, so on an offline run (the boot
   cron fires 45s in) they warn and the module carries on — and it then skips
   the config that would *name* the missing package, since yazi rejects its
   whole config over one bad reference. The next run with a network finishes it.
15. **`57-image-viewer`** *(desktop)* — **nsxiv** plus
   **`libheif-plugin-libde265`**, the **`b-images`** wrapper (`image-viewer/`,
   linked into `~/.local/bin`: one image opens every image in its folder,
   starting at it, so n and p walk the folder; several files open as given),
   the **`win-title`** hook (linked into `~/.config/nsxiv/exec/`: nsxiv can never
   zoom out below the whole image — any lower zoom, from `-`, the wheel or a pinch,
   is sent back with `w`), and the three places that have to agree on
   which program shows a picture. It owns yazi's `[opener] image` key (Enter on
   an image → `~/.local/bin/b-images -- %s`, `orphan = true` so quitting yazi
   does not take the viewer with it), and **migrates the `firefox` line** `55-yazi` used to
   write there; an `[opener]` block naming neither is treated as hand-written
   and left alone. **`%s`, not `"$@"`** — yazi interpolates its own placeholders
   into `run` and then hands the result to a shell with *no* positional
   arguments, so a `"$@"` written there is live shell syntax that expands to
   nothing: the viewer launches with no file and exits, which looks exactly like
   the key doing nothing at all. `yazi --version` does not catch it, because the
   TOML is valid — only meaningless. The placeholders are `%s` (every selected
   file), `%s1` (just the first) and `%d1` (its parent dir); `strings $(command
   -v yazi)` around `[opener]` is the authority for the version you have. It writes `~/.i3rc/07-image-viewer.local` —
   `for_window [class="(?i)^nsxiv$"] border pixel 3` (the terminal's width, no title bar) — because the i3 config
   floats every window with `border normal 3`, and a title bar is the widest
   thing between you and a photo; `07-` sorts after `06-colors.local` and before
   `config.local`, so `border none` there still wins, and after
   `90-tiling-mode.local` nothing changes for the tiling desktop. That rule only
   bites while the i3 config's catch-all is **two** `for_window` lines rather
   than one chained `floating enable, border normal 3`: i3 re-runs the whole
   assignment list from *inside* a command list, right after `floating enable`
   finishes, so the chained form resumes afterwards and puts its own border back
   over any per-app rule — being read last is not enough, and nothing reports
   it. The module greps for the chained form and warns, rather than patching a
   file that belongs to the i3 repo. Finally it
   points `xdg-mime` at `nsxiv.desktop` for the raster image types (a copy in
   `~/.local/share/applications` whose `Exec` is `b-images %F`), which is what
   a browser download or a mail attachment opens with — Ubuntu leaves that at
   whichever browser registered last, so a double-clicked photo opens a new tab.
   **SVG is deliberately not in that list**: imlib2 rasterises it once at a fixed
   size, so zooming gives you big blurry pixels — that one stays with the browser.
   The `libde265` half is the part worth knowing about. Ubuntu ships libheif with
   the **AV1 plugins only** (`aomdec`/`aomenc`), so AVIF decodes out of the box and
   **HEIC does not** — a phone's `.heic` is HEVC. Nothing reports a missing codec;
   the image just fails to open, in nsxiv and equally in Loupe, gThumb and the
   file-manager thumbnailer. Installing that one package fixes all of them at once.
   PDFs are the same idea, one module along: [`75-pdf-viewer`](#what-the-necessary-tier-installs)
   owns `[opener] pdf` and the `application/pdf` rule, and inserts that rule into
   the `prepend_rules` array this module writes.
16. **`58-video-player`** *(desktop)* — **VLC**, and the same three places that
   have to agree on which program plays a video. It owns yazi's `[opener] video`
   key (Enter on a video → `vlc -- %s`, `orphan = true`, `%s` so a
   multi-selection becomes one playlist) and inserts a `{ mime = "video/*", use =
   "video" }` line into the shared `[open] prepend_rules` array, the way
   `75-pdf-viewer` does. Without it yazi's own preset sends a video to
   `xdg-open`, and `xdg-open` has no default for video types, so it walks
   `mimeinfo.cache` and hands the file to whichever browser registered last —
   so an `.mp4` would open in Firefox. It writes
   `~/.i3rc/08-video-player.local` — `for_window [class="(?i)^vlc$"] border
   pixel 3` (the terminal's width, no title bar) — for the reasons under `57-image-viewer`, and points `xdg-mime` at
   `vlc.desktop` for the common video types (`mp4`, `mkv`, `webm`, `mov`,
   `avi`, `mpeg`, `flv`, `wmv`, `3gp`, `ogv`, `m4v`). Audio is left alone.
   A `video` opener or an `[open]` block this repo did not write is left as it
   is, with the line to add printed instead.
17. **`59-easyeffects`** *(desktop)* — **EasyEffects**, a system-wide equalizer
   on PipeWire: every app's sound goes through it. The apt package; the presets in
   [`easyeffects/presets/`](easyeffects/README.md) copied to
   `~/.local/share/easyeffects/output/` (`--seed`: only `./setup.sh` puts a changed
   one back); `ble-easyeffects-start` linked into `~/.local/bin` and an autostart
   entry for it in `~/.config/autostart/`, which i3's `dex --autostart` runs. It
   starts EasyEffects with no window and loads the **EarPods** preset the first time
   only, so a preset you pick later stays. `easyeffects -b 1` / `-b 2` turns the
   effects off / on. One preset per earphone model (bass enhancer → AutoEQ
   correction → limiter), which fits only that model: how to add one for
   other earphones is in [`easyeffects/README.md`](easyeffects/README.md).
18. **`60-flameshot`** *(desktop)* — screenshot tool (i3's `$mod+Shift+s`); apt package.
19. **`62-wallpaper`** *(desktop)* — `b-wallpaper`, linked into `~/.local/bin`:
   it cycles the images in [`wallpapers/`](wallpapers/README.md) with `feh`.
   That folder is gitignored (bar its README, the script and `default.jpg`, the
   wallpaper a fresh clone starts with), so your images stay on the machine. `$mod+Shift+w` shows the next one, through
   `~/.i3rc/09-wallpaper.local`; i3's `set_background.sh` runs
   `b-wallpaper restore` on login and reload, and keeps the solid colour when
   the folder is empty. `b-wallpaper auto 300`, started by i3 on login, shows the next one every 5
   minutes. `b-wallpaper prev|random|list` for the rest.
20. **`63-blank-screen`** *(desktop)* — `b-blank`, linked into `~/.local/bin`, on
   `$mod+x` through `~/.i3rc/10-blank-screen.local`. It turns the focused workspace
   off: workspace `N` is renamed `off-N`, so its windows and layout stay as they
   are, and a new empty `N` takes its place. Visiting `N` then shows only the
   wallpaper and the PC's name in red binary, bottom-right (a see-through,
   borderless Alacritty window, tiled alone on `N`, so `$mod+hjkl` moves focus
   off it like off any single window). `$mod+x` on `N` (or on
   `off-N`) turns it back on. A window opened on `N` while it was off joins the
   others.
   In i3rc's layer desktop (`$mod+y`) `$mod+x` hides only the windows of the active
   layer of the focused monitor, through `layers.py`, and shows them again: no rename,
   no binary name, the layer stays in the bar, and the window counter (like `0/2`)
   says something is hidden.
   `$mod+z` does the same for one window: the window waits in the scratchpad and
   a see-through window takes its exact spot, tiled or floating. Only the border
   stays, with just the wallpaper inside it (no name in binary: that shows only
   when `$mod+x` turns the whole workspace off). `$mod+z` on that cover puts the window
   back. Closing the cover with `$mod+q` closes the hidden window too, in one press
   (a window that asks to save first comes back, so you can answer).
   In the layer desktop the cover takes the window's layer and pin, so it stays in that
   layer and moves like the window; sent to another layer, the window comes back there.
21. **`64-lock-screen`** *(desktop)* — `b-lock`, linked into `~/.local/bin`, shows
   `wallpapers/default.jpg`, the login screen's picture, on the lock screen, with a
   sunken gruvbox well in the middle of each monitor. It draws that picture with
   Pillow, once per monitor layout (kept in `~/.cache/b-lock`), then runs
   `i3lock -i` on it; i3lock's typing ring shows inside the well, in its own colours.
   The i3 repo's `scripts/lock.sh` calls it for `$mod+Shift+x`, the power menu
   and suspend (`xss-lock`), and falls back to plain `i3lock` without it.
22. **`70-firefox`** *(desktop)* — [Firefox](https://www.mozilla.org/firefox/) from
   **Mozilla's own apt repo**, pinned above the Ubuntu archive — explicitly *not*
   the snap that `apt install firefox` would pull. The snap's `desktop-launch`
   wrapper overwrites `XCURSOR_PATH` with two read-only snap-internal dirs,
   dropping `~/.icons` (and so the macOS cursor from `50-fonts-cursor`) out of
   libXcursor's search path — the pointer visibly changes shape over every
   Firefox window, and no setting on your side can fix it. The pin names the
   Firefox packages only, not `Package: *`, so it can't drag an installed
   Thunderbird over to Mozilla's build as a side effect. It also exports
   `MOZ_LEGACY_PROFILES=1` in `~/.xsessionrc`, so Firefox opens the `Default=1`
   profile of `profiles.ini`, the one `~/.firefox` configures.
   Then it removes the Firefox snap Ubuntu ships, unless that snap holds a
   profile in `~/snap/firefox` — then it warns and leaves it.
   Scope is the **package**, not the configuration: prefs, add-ons, Vimium C and
   the browser key bindings are their own repo (`~/.firefox`, the
   `firefox-config` core entry) — see [Firefox config](#firefox-config) below.
23. **`75-pdf-viewer`** *(desktop)* — **Okular**, and which program opens a PDF
   in the two places that have to agree on it: yazi's Enter and `xdg-open`. It
   installs the `okular` package itself (its `modules.conf` id is `okular`, in
   the necessary tier), then writes yazi's `[opener] pdf` key (`okular -- %s`,
   `orphan = true`, so quitting yazi does not take the viewer with it) and points
   `xdg-mime` at `okularApplication_pdf.desktop` for `application/pdf` — plus
   `application/x-gzpdf` and `application/x-bzpdf`, a gzipped and a bzipped PDF.
   **Markdown opens in Okular too**, from yazi: one `{ url = "*.{md,markdown}",
   use = [ "pdf", "edit" ] }` rule sends a `.md` to the same opener. It goes by
   the file name, because `file` calls a `.md` `text/plain`, which yazi's preset
   would hand to vim. `edit` is second in the list, so **Shift+O still offers
   vim**. `xdg-open` keeps `text/markdown` on vim — see `76-text-editor`.
   If the install could not run (no `sudo` under the boot cron), it falls back to
   **Firefox** for PDFs and writes no markdown rule. The Firefox line is
   `firefox %s` with **no `--`**: Okular's Qt parser takes `--` as "no more
   options", which is what stops a file named `-report.pdf` being read as one,
   and Firefox has no such notion — it would try to open `--` as a URL. `%s`, not
   `"$@"`, for the reason spelt out under
   [`57-image-viewer`](#what-the-necessary-tier-installs). The next run with
   Okular rewrites that line; the rewrite is keyed on the `desc` in the line, so
   it is only ever a line this repo wrote that gets replaced.
   `57-image-viewer` owns `[opener] image`, this one owns `[opener] pdf`, and
   they **share the `[open] prepend_rules` array**, because TOML cannot carry
   two `[open]` tables: this module *inserts* its `{ mime = "application/pdf",
   use = "pdf" }` line into the array 57 already wrote rather than opening a
   second block. A `pdf` opener or an `[open]` block carrying neither of this
   repo's signatures is treated as hand-written and left alone, with the line to
   add printed instead — a duplicate key would make yazi throw out the whole
   config, which costs you far more than the key you already set.
24. **`76-text-editor`** — **which program opens a text file**, in the same two
   places: yazi's Enter and `xdg-open`. It installs nothing. Two separate holes
   it fills. yazi's built-in rules send `text/*` to `$EDITOR` and stop there, but
   a `.yaml` is `application/yaml` and a `.toml` is `application/toml` — neither
   is `text/*`, so both fall through to the catch-all and out to `xdg-open`. And
   `xdg-open` has no default for those types either, so it falls back to
   `mimeopen`, which walks up to the parent type `text/plain` and takes the first
   entry in `mimeinfo.cache` — `okularApplication_txt.desktop`, because Okular
   claims `text/plain` and sorts first. Okular is always installed, so without
   this module every `.yaml`, `.md`, `.log` and `.conf` on the machine would open
   in a PDF reader. So this module adds one `[open]` rule pointing the text-ish
   `application/*` types at yazi's `edit` opener, and points `xdg-mime` at a
   generated `~/.local/share/applications/ble-vim.desktop` for `text/plain`,
   `text/markdown`, the three yaml spellings, `application/toml`,
   `application/sql` and `application/x-shellscript`.
   The desktop file is **generated and not Ubuntu's `vim.desktop`**, because
   `vim.desktop` is `Terminal=true` and `xdg-open` **ignores that key** — it runs
   `Exec` as-is, so vim would land on whatever stdout it was handed instead of a
   window. Ours is `alacritty -e vim %F` (`x-terminal-emulator -e vim %F` when
   Alacritty is absent), `NoDisplay=true` so it stays out of the app menu next to
   Ubuntu's own Vim entry. It shares the `[open] prepend_rules` array with
   `57-image-viewer` and `75-pdf-viewer` the same way those two share it, and
   leaves a hand-written `[open]` block alone with the line to add printed
   instead. On a **server** the yazi half still runs and the `xdg-mime` half is
   skipped — there is nothing to open a window with.
25. **`77-spreadsheet`** *(desktop)* — **LibreOffice Calc**, and which program
   opens a spreadsheet. It installs the `libreoffice-calc` package, then points
   `xdg-mime` at `libreoffice-calc.desktop` for `text/csv`,
   `text/tab-separated-values`, xlsx, xls and ods. Without it a `.csv` inherits
   `text/plain`'s default, so a downloaded csv opened in vim. yazi's Enter on a
   `.csv` still opens vim (yazi sends `text/*` to `$EDITOR`); an xlsx or ods
   falls through to xdg-open and lands in Calc.
26. **`80-arandr`** *(desktop)* — GUI for xrandr (monitor layout); apt package.
   ARandR shows no refresh rate, and X starts each monitor at its preferred mode,
   often 60 Hz and sometimes not its biggest resolution. So the module links three
   scripts into `~/.local/bin` and writes `~/.i3rc/11-monitor-layout.local`, whose
   `exec_always` runs **`b-monitor-layout`** (`monitor-layout/b-monitor-layout`):
   - **At login** it restores the layout saved for this set of monitors: which
     ones are on, resolution, refresh rate, position, rotation, primary. A set is
     told apart by each monitor's EDID (the ID the monitor sends) and its port, so
     the same monitors on the same ports get the same layout back. Monitors it has
     never seen get `b-primary-monitor`, then `b-max-hz` (below). Either way each
     monitor runs at the highest refresh rate of its resolution: a saved layout
     keeps its resolution and position, but never a lower rate.
   - **Then it stays on** and saves every change within 10 seconds (ARandR,
     `b-max-hz` by hand…). Plugging in a set it already knows restores that set's
     layout. At an i3 restart it only saves. Layouts are in
     `~/.config/b-monitor-layout/`, one file per set: delete one to forget it.
   - After it changes the layout, and once at login, it paints the wallpaper
     again (`b-wallpaper restore`): feh draws it for the monitors it saw, so a
     later layout change left it out of place.
   - By hand: `b-monitor-layout save`, `b-monitor-layout restore`.

   **`b-max-hz`** (`max-hz/b-max-hz`) sets every monitor that is on to
   its best standard resolution (the plain `WIDTHxHEIGHT` mode with the most pixels;
   interlaced and custom modes are skipped), then to that resolution's highest rate.
   Monitors in one row are packed again left to right
   in the same order, so a bigger one does not overlap its neighbour; other layouts
   keep their positions. A monitor that is off stays off.
   **`b-primary-monitor`** (`primary-monitor/b-primary-monitor`):
   on a laptop with external monitors, an external one becomes
   primary, and the laptop screen goes last, on the right. DisplayPort (or DVI) wins
   over HDMI: laptop + DP + HDMI gives `DP | HDMI | laptop`. Workspace 1 moves to the
   primary and workspace 2 to the laptop. A laptop alone, or a PC with no laptop
   screen, is left as it is.
27. **`90-opencode`** *(secondary)* — [opencode](https://opencode.ai) terminal
   AI coding agent via its official user-local script (installs to
   `~/.local/bin/opencode`). That script is fetched from `opencode.ai` and piped
   into `bash`, which is why opencode sits in **`secondary`**: reaching this
   module at all means you ticked it. It seeds the built-in **gruvbox** theme in
   `~/.config/opencode/tui.json` — opencode writes that file itself when you
   change the theme in the TUI, so `./boot.sh` leaves it alone and runs
   `opencode upgrade` instead.

### Baseline config: `05-defaults`

A machine that has never been set up is missing more than programs: it is
missing the small files those programs read. `basic/05-defaults.sh` runs first
in the `necessary` tier and creates each of them **only when it isn't there**.

| File | What it gets, and why |
| --- | --- |
| `fonts.local` | a copy of `fonts.local.example`, every line commented out. Changes nothing until you uncomment one — but the file to edit exists instead of a hint telling you to make it (see [font sizes](#font-sizes-per-machine-fontslocal)) |
| `settings.local` + `aliases.local` | `settings.local` is a copy of its `.example`, **values live** — a working base (editor, colours), not a blank file; `aliases.local` starts empty (the shared aliases are in the tracked `aliases`). The two files you edit to change every machine at once (see [one file for every machine](#one-file-for-every-machine-settingslocal)) |
| `~/.local/bin` + `~/.profile` | the directory `lazygit`, `yazi`, `fzf` and `temps` install into, plus the line that puts it on `PATH`. Ubuntu's own `~/.profile` adds it *only if the directory already exists*, so on a fresh machine it never does. The line is **appended** to the `~/.profile` you have; a machine with no `~/.profile` at all gets a minimal one |
| `~/.ssh/config` | `AddKeysToAgent`, `ServerAliveInterval 60` — so a long remote session doesn't drop silently. Mode `600`, or `ssh` refuses to read it. The key itself belongs to [`20-ssh`](#what-the-necessary-tier-installs) |
| git | `init.defaultBranch=main`, `pull.rebase=false`, `push.default=simple`, `core.editor=vim` — **per key, not per file**, so a `~/.gitconfig` holding only your name still gets them and a key you set yourself is never touched |
| `~/.Xresources` | Xft antialiasing and hinting for X apps that read them from here. `./boot.sh` merges this file at every boot — but only if there is one |
| `user.name` / `user.email` | **not** written. A wrong identity ends up inside commits, so the module prints the two `git config` commands and leaves it to you |

Everything above is `--if-missing` (or `ensure_line`), which is the one kind of
write [the reset](#reset-re-running-setupsh) leaves alone: run `./setup.sh` on a
machine you have configured by hand and this module changes nothing.

`fonts.local` and `~/.Xresources` are skipped on a server, along with the rest of
the [desktop-only](#desktop-vs-server) set. `./boot.sh` does not run this module
at all — a file you deleted on purpose stays deleted until you ask for a setup.

### Firefox config

The browser is installed here; **how it is configured is its own repo** —
[`configuration-firefox`](https://github.com/Spuppateddu/configuration-firefox), cloned to
`~/linux-configuration/firefox` and reachable as `~/.firefox`, exactly like zsh,
vim, tmux, alacritty and i3.

The split is the same one alacritty has: **the package is this repo's business,
the configuration is the tool's.** `70-firefox` owns the apt repo, the pin, the
deb and which profile opens — the parts that are about Ubuntu rather than about
Firefox. Everything else is `~/.firefox`:

| File | What it carries |
| --- | --- |
| `user.js` | curated prefs — toolbar layout, Gruvbox theme, blank new tab, no autofill/password manager, Firefox's speculative connections kept on |
| `chrome/userChrome.css` | hides the whole browser UI; **Ctrl+Shift+B** toggles it back |
| `extensions.conf` | the add-on catalogue, as `id\|amo-slug\|label\|default` |
| `vimium-c-settings.json` | Vimium C's Gruvbox hint/HUD CSS and its one key mapping |
| `autoconfig/` | `firefox.cfg` + `autoconfig.js` — the browser-level key bindings, installed into `/usr/lib/firefox` |

That repo's `README.md` documents all of it: the chromeless UI and its
`Ctrl+Shift+B` toggle, the Super+h/j/k/l tab keys and the one-second header peek
they trigger, why the bindings are at the browser level rather than in Vimium C,
and exactly which parts of your profile are never touched (bookmarks, history,
cookies, logins, sessions, containers, your list of search engines — all of it).
The one search setting it makes: DuckDuckGo becomes the default engine, in
Firefox, Chrome and Brave, through each browser's policy file.

**Which add-ons get installed is a question**, asked with all the others:

```
══ Firefox — which add-ons to install ══
   Installed by Firefox's own policy and kept updated from AMO. Unticking one
   never uninstalls it — do that in about:addons.
 ❯ [x] uBlock Origin — content blocker
   [x] Vimium C — vim keys for the web, fast link hints
   [x] Gruvbox — the browser theme user.js selects
   [ ] Bitwarden — password manager (needs your account)
   [ ] Wappalyzer — what a site is built with
```

The rows come from `~/.firefox/extensions.conf`, and the answer goes down as
`--extensions=…` — so add-ons are declared by Firefox's enterprise policy
(`/etc/firefox/policies/policies.json`, `installation_mode: normal_installed`)
rather than by copying `.xpi` files around. Your choice is remembered in
`~/.cache/firefox-config/extensions` so `boot.sh` re-applies it instead of
resetting to the repo's defaults.

On a machine that has never cloned the repo the list can't be built *here* yet —
there is no `extensions.conf` on disk until section 3 clones it — so this run
says so and asks nothing. You still get the question: with no `--extensions=` to
go on, the repo's own `install.sh` draws the same list itself a moment later,
once section 3 has cloned it. Every run after that asks up here instead, and the
installer stays quiet.

### Design: light repos, one orchestrator

Each tool keeps its own repo (under `~/linux-configuration/`, reachable as
`~/.zsh` or `~/.bash`, `~/.vim`, `~/.tmuxrc`, `~/.alacritty`, `~/.i3rc`) and **its own
install logic** — an idempotent `install.sh` at the
repo root that installs deps, wires configs, and reloads live where possible.
This repo only clones/updates them (per `tools.conf`) and calls that script;
it never reimplements a tool's install. Anything cross-cutting that would
otherwise bloat a single repo — the cursor theme, the shared Nerd Font — lives
**here** instead.

## ⏻ Idle poweroff

These machines are woken with Wake-on-LAN, and their BIOS is set to power on
again after a power loss. A blackout at 3am therefore boots every box in the
house — and with nobody home they sit at the login screen for days.
`basic/25-idle-poweroff.sh` installs the other half of that setting: a root
systemd timer that powers the machine back off once it is demonstrably unused.

It lives here, and not in a shell config repo, because it is a **systemd unit,
not a shell setting**. Which shell you type at has nothing to do with whether the
machine should turn itself off, and `setup.sh` installs only the one shell repo
you picked — so a zsh machine would never have got it. One copy, every machine.

| Situation | Powers off after |
| --- | --- |
| Screen locked (`i3lock`) | **20 min** — locking is the human saying they left |
| Unlocked desktop | **1 h** with no key or mouse event (`xprintidle`) |
| Sitting at the LightDM login window | **1 h** — the blackout case |
| Headless, or no X at all | **20 min**, counted from the first check after boot |
| Someone was on ssh | never while connected, then **20 min** after the last one left |
| Media playing | never, for as long as it plays |
| An agent that is busy, or a tmux job that is printing | never, until it has been quiet 20 min |
| Less than 15 min since boot | never — you were probably about to log in |

The waiting time is **not one number**: it comes from what was last happening on
the machine. Somebody sat at an unlocked desktop gets the full hour, because a
person reading a long page is still using it. Somebody who locked the screen said
they were leaving, so ten minutes is enough. A box with no screen at all has
nobody in front of it by definition, so it too gets ten. And an ssh client, a
film or a working agent are not a countdown at all — they are a hard stop, and
the clock only starts once the last of them is gone.

It never powers off silently. At the limit it sends a desktop notification and a
`wall`, waits two minutes, and only then pulls the plug — any activity in that
window cancels it.

And it will not power off **at all** while:

- the 1-minute load average is above `0.5` — a build, a render, a backup;
- **anyone is connected over ssh** — an open shell, an `scp`, an `sftp`, a
  `ssh -N` port forward, a remote editor. This one never expires: an ssh session
  that has been quiet for hours still counts as in use, so a box you left a
  build running on cannot power off underneath you. Connections are found
  through logind, and the ssh sockets themselves for the ones that open no
  session — so a non-standard ssh port needs no configuration. A session you
  logged out of but that left a process behind (a tmux server, a `nohup` job)
  stays listed by logind as `closing`; that is not a connection, and what it
  left behind is judged by the agent and tmux rules instead. Set
  `BLOCK_ON_SSH=false` on a machine something keeps a permanent ssh link to;
- **for 20 minutes after the last ssh connection closed** (`SSH_GRACE_MINUTES`).
  A desktop or a login screen counts its idle time in X, and logging out of ssh
  does not touch that counter, so without this grace the machine would power off
  two or three minutes after you type `exit`. Reconnect inside those 20 minutes
  and the clock starts again from the new disconnection;
- **media is playing** (`BLOCK_ON_MEDIA`) — a film, a video call, music. The
  test is the sound card, not a list of players: PipeWire and PulseAudio alike
  report a sink as `RUNNING` only while something is actually feeding it, and
  drop it to `IDLE` within a second of the audio stopping. Players that mute
  themselves are caught by the freedesktop *idle* inhibitor they take out
  instead (`mpv`, VLC, a browser playing fullscreen video);
- **a coding agent is running and has been busy in the last 20 min**
  (`BLOCK_ON_AGENT`, `AGENT_SILENT_MINUTES`) — `claude`, `opencode`, `codex` and
  friends, matched by process name. This is the one case the load average
  provably cannot catch: an agent waiting on its API uses almost no CPU, for
  minutes at a time, and powering the machine off under it throws the work away.
  The idle half matters just as much in the other direction: an agent sitting
  at a prompt waiting for *you* is not working, and should not keep the machine
  up all night. Busy is measured in CPU, not in printing, because a full-screen
  agent repaints its prompt for ever: every check compares the process's CPU
  time with the previous check, and a minute at or above `AGENT_BUSY_PERCENT`
  (3% of one core) restarts the 20-minute clock. An agent at its prompt sits
  at 1-2%; one streaming an answer or running a tool sits far above. Set
  `AGENT_SILENT_MINUTES=0` to go back to "any running agent blocks for ever";
- **a tmux pane is running something that is not a shell, and printing**
  (`BLOCK_ON_MUX`, `MUX_SILENT_MINUTES`) — the long job you left in a detached
  window. An idle prompt does not count, and neither does a job that has gone
  silent for 20 minutes. A pane running one of the agents above is left to the
  agent rule, which knows repainting is not working;
- **the machine booted less than 15 minutes ago** (`MIN_UPTIME_MINUTES`). These
  boxes are woken by Wake-on-LAN and by the BIOS after a blackout; a headless
  wake that powered off again before you could connect would leave you with a
  machine you cannot reach without walking to it;
- a tty or ssh login has written to its terminal within the last hour, on
  systems that still keep `utmp`;
- a systemd `block` inhibitor is holding shutdown, which is the clean way to
  protect a long job: `systemd-inhibit --what=shutdown --why='ripping a disc' -- make -j16`;
- a `b-idle keep` hold made in the last 3 hours is in force, or `ENABLED=false` is set in the config.

To turn it off for good on one machine, set `BLE_IDLE_POWEROFF=false` in
`settings.local` and run `./setup.sh`: the timer is stopped and disabled, and
every run says so. Set it back to `true` to turn it on again.

### How "still working?" is answered

The kernel stamps a terminal's `mtime` every time something is printed on it
(throttled to about 8 seconds, which is far finer than we need). So the question
"is this job still doing something, or is it parked waiting for me?" has a cheap
and completely generic answer: *when did it last print anything?* No list of
agents, no per-tool integration, and it works the same for `make`, `rsync` and a
coding agent. `tmux` hands us each pane's tty directly; for a bare process we ask
`ps` for its controlling terminal.

Two honest limits:

- **A full-screen program that redraws is never silent.** A program that repaints
  a status bar or a spinner keeps stamping its tty whether it is working or
  waiting for you, so for a tmux pane the expiry never fires for it. The agents
  in `AGENTS` are the known offenders, and they are judged by CPU instead.
- **A job with no terminal at all** — output piped to a file, or started as a
  service — cannot be judged this way, so it counts as *in use*. Powering off
  underneath it is the worse mistake.

There is deliberately **no "a tmux client is attached" rule**. Attached over ssh
is already held by the ssh check; attached at the machine itself is already held
by the X idle timer. Blocking on attachment as well would mean a desktop with a
tmux window open could never power off at all.

A graphical session that exists but cannot be measured — a Wayland compositor,
an unreadable Xauthority — counts as *in use*. Powering off a desktop we cannot
see is the one mistake here that cannot be undone.

Day to day you only ever type `b-idle`. It is a **script** in `~/.local/bin`,
not a shell function, so zsh and bash both get it from the same single file:

```sh
b-idle               # what it sees right now, and how close it is to powering off
b-idle keep NAME     # keep it up for the next 3 h; again = 3 h from now, never more
b-idle on NAME       # release that hold now; it powers off on its own once idle again
b-idle on            # release every hold
b-idle holds         # list the holds in force, how long each has left, who made it
b-idle log           # what it has actually done, from the journal
```

A hold is for work the checks above cannot see: a job with little CPU, no
terminal and no ssh session open, such as an agent on another machine that
drives this one over short ssh calls. `keep` and `on` need **no sudo**, so that
agent can run them over ssh with no password prompt:

```sh
ssh odissea b-idle keep music-scan   # at the start of the job, and again every hour or two
ssh odissea b-idle on music-scan     # at the end
```

**A hold lasts 3 hours, never more** (`HOLD_MINUTES` in the config). Running
`keep` again does not add 3 hours: it sets the end back to 3 hours from *now*.
So a job that needs the machine longer must keep renewing it, and a hold
somebody forgot to release ends on its own — the machine can never stay on all
night just because an agent said "keep it up" in the afternoon. The timer counts
from the hold file's mtime, so this holds for any hold whatever wrote it. A file dated
in the future is thrown away, not trusted.

Give each job its own name (letters, digits, `.`, `_`, `-`; `manual` if you
leave it out). The machine stays up while **any** hold is left, so ending one
job never cuts off another one still running. Each hold is a file in
`/run/idle-poweroff/holds/`, a sticky directory everybody can write to, like
`/tmp`: you can only remove your own holds, and `b-idle on` with no name falls
back to sudo for anybody else's. `/run` is a tmpfs, so no hold outlives a reboot
either.

### Only one thing may power the machine off

If the [`autosuspend`](https://autosuspend.readthedocs.io/) daemon is installed
and enabled, `install.sh` **masks it**. Two systems that can both pull the plug
is one too many, and by its own documentation `autosuspend` does not treat a
merely *connected* ssh session as activity — so a machine running both can still
die under an open shell, however careful this script is. Its config is left on
disk untouched; undo with:

```sh
sudo systemctl unmask --now autosuspend.service
```

Settings live in `/etc/idle-poweroff.conf`, written once on the first install and
never overwritten afterwards — the same idea as the `.local` alias file, so
`boot.sh` re-running the installer can never undo them. Every key is documented
in there; the ones worth knowing are `IDLE_MINUTES`, `LOCKED_MINUTES` and
`MAX_LOAD`. To keep one machine on for good, set `ENABLED=false` there, or
set `ENABLED=false` in `/etc/idle-poweroff.conf`.

It needs root — it writes a systemd unit and calls `poweroff` — and a machine
booted with systemd. Without either, `install.sh` says so and installs the rest
of the shell config as usual.

If you also run the [i3 config](https://github.com/Spuppateddu/configuration-i3),
its DPMS timer blanks the panel at 50 minutes, ten minutes before this fires — so
a dark screen is the visible warning that the machine is about to go.

## 🧹 Browser clean

Every few days, the browsers you choose are emptied of what browsing leaves
behind, and keep what you saved on purpose. `./boot.sh` does it at boot;
`b-browser-clean` does it by hand.

**Which browsers:** `./setup.sh` asks, in a checklist of the browsers this
machine has (Firefox, and Google Chrome and Brave when installed). Nothing is
ticked at first. **How often:** `BLE_BROWSER_CLEAN_DAYS` in `settings.local`,
7 when not set.

| Deleted | Kept |
| --- | --- |
| history and the downloads list | passwords (and the key that unlocks them) |
| cookies — you are logged out of every site | credit cards and addresses |
| cache, and site data: local storage, IndexedDB, service worker caches | bookmarks |
| form history (what you typed in fields) | extensions and their own data |
| site permissions (camera, notifications, …), per-site zoom, certificate exceptions | the browser's settings, the ones the config repos write |
| open tabs (the session it would restore) | search engines |

Bookmarks and history share one database in Firefox (`places.sqlite`), and cards
and form history share one in Chrome and Brave (`Web Data`), so for those files
`browser-clean/clean.py` deletes the rows and keeps the file. Permissions in
Chrome and Brave sit inside `Preferences`, next to the settings: only the
per-site part is emptied. Every Firefox profile in `profiles.ini` and every
Chrome/Brave profile (`Default`, `Profile 1`, …) is cleaned.

**The timer.** Each ticked browser has a date in
`~/.cache/best-linux-environment/browser-clean`: its last clean. Ticking a
browser writes **today**, so the first clean comes `BLE_BROWSER_CLEAN_DAYS`
days later, never the same day. Every boot checks the dates; one that is due is
cleaned, and its date moves to now. Unticking a browser drops its line.

**An open browser is never touched.** Deleting files under a running browser
breaks its profile, so a browser whose lock is held by a live process (Firefox's
`lock`, Chrome's `SingletonLock`) is skipped, with a warning, and tried again
at the next boot. A lock left by a crash does not count. At boot nobody has
opened a browser yet, which is why `./boot.sh` cleans first, before the pulls.

```
b-browser-clean                  # which browsers, last clean, next one due
b-browser-clean run              # clean the ones that are due (what boot runs)
b-browser-clean now              # clean every ticked browser now, whatever the date
b-browser-clean now firefox      # just this one (firefox, google-chrome, brave)
b-browser-clean now --dry-run    # say what would go, delete nothing
```

Use `b-browser-clean now` when a boot missed it — the PC was not rebooted for a
while, or the browser was already open. Close the browser first.

## What the `secondary` tier installs

Extra apps, each a standalone script in `advanced/`, listed in one checkbox list
with **nothing pre-ticked**. Leaving every box unticked still gives you a
complete environment — nothing else in the repo depends on any of these.

Anything already installed shows as `✓ installed` and pre-ticked rather than
being hidden, so the list is an honest picture of the machine. Re-installing is a
no-op.

**Unticking an installed app uninstalls it — but only after you say yes.** Right
after the list, a second one shows just the apps you unticked that are on the
machine, with **nothing ticked**:

```
══ Uninstall — you unticked these, and they are installed ══
   Tick each one to REMOVE in section 3. Left unticked, it stays and nothing changes.
 ❯ [ ] TablePlus — database GUI   ✓ installed
```

Tick one and section 3 runs its script with `--uninstall`. A bare enter, or no
terminal at all, removes nothing. Each script removes what it added — the package,
its apt repo and key, its helper scripts and autostart entries — and keeps your
data: Docker's images in `/var/lib/docker`, Steam's games, browser profiles, app
settings. Packages are `apt-get remove`d, not purged, and `apt autoremove` is left
to you. `sshd` refuses to remove itself from inside an ssh session.

Most are graphical and so tagged `gui` in `modules.conf`, which drops them from
the list entirely on a server. `docker`, `lazydocker`, `opencode`, `claude-code`, `skills`, `sshd`,
`auto-updates`, `megacmd`, `google-chrome` and `chrome-headless` are the exceptions — CLI, scope `all` — so they
still appear on a headless box, and can be installed there directly (Chrome is on
that list because `chrome-headless` needs it, and **headless** use needs no display):

```bash
./setup.sh only docker      # server-friendly, and pulls in lazydocker too
```

### Paired tools: git → lazygit, docker → lazydocker

A TUI is worth having exactly when the thing it drives is there, so both pairs
are wired rather than asked about:

- **git → lazygit** — `basic/40-lazygit.sh` installs the git TUI on every
  machine, and skips itself when `git` is absent (only reachable when `00-base`
  couldn't run — no `sudo` under the boot cron, say).
- **docker → lazydocker** — `advanced/docker.sh` chains into
  `advanced/lazydocker.sh` once the daemon is in, so picking `docker` gets you
  both. One direction only: `lazydocker.sh` *says* when Docker is missing but
  never installs it, so a TUI install can't quietly set up a system daemon.
  Picking `lazydocker` alone is fine and gets just the TUI.

**To add one:** drop an `advanced/<name>.sh` file, then add **one line** to
[`modules.conf`](modules.conf). The script should:

- source `lib/common.sh`;
- define `is_installed()` (its detection, e.g. `apt_installed <pkg>`);
- answer `--check` up top — `[[ "${1:-}" == "--check" ]] && { is_installed && exit 0 || exit 1; }`
  (this is what the manifest's `check` column calls to mark it `✓ installed`);
- early-exit when `is_installed` so re-runs are no-ops (`docker` is the one
  documented exception — see below).

For an app that is just one package from the Ubuntu repos, that last point is a
single line — `apt_app_module <pkg> "<Label>" --desktop` does the title, the
server skip, the already-installed check and the final `ok`. See
[`advanced/xournalpp.sh`](advanced/xournalpp.sh).

The manifest line is what puts it in the list:

```
secondary|xournalpp|gui|script|run:advanced/xournalpp.sh|Xournal++ — annotate and sign PDFs
```

| App | Source |
| --- | --- |
| `brave` | [Brave apt repo](https://brave.com/linux/) |
| `xournalpp` | Ubuntu repos |
| `auto-updates` | Ubuntu repos (`unattended-upgrades`, already there on a stock install) + `updates/52best-linux-environment` → `/etc/apt/apt.conf.d/` — the daily automatic run installs **bug-fix updates too**, not only security fixes. Unticking removes the file and goes back to security only. See [Updates](#updates) |
| `steam` | multiverse (`steam-installer`) + i386 |
| `tableplus` | [TablePlus apt repo](https://tableplus.com/linux) |
| `megacmd` | [MEGA apt repo](https://mega.io/cmd) (`xUbuntu_<release>`) — MEGA from the terminal, scope `all`: it works over ssh on a server with no desktop. Log in once inside `mega-cmd` with `login <email>` — the one-shot `mega-login` never asks for a password, it wants it on the command line (so in your shell history) — then `mega-sync <local folder> <MEGA folder>` (a folder another account shared with you is `<their email>:<folder>`, see `mega-mount`). The module writes `~/.config/systemd/user/mega-cmd.service` and turns on linger, so `mega-cmd-server` and its syncs run from boot, not from the first `mega-*` command. The package writes its own `megaio.sources`; the module then drops its `mega.nz.list`, since two sources with different `Signed-By` keys make apt fail. **Replaces MEGAsync**: on a machine that has the MEGAsync app, it is removed with its autostart. Its syncs are not carried over — re-add them with `mega-sync` |
| `opencode` | [opencode.ai](https://opencode.ai) install script → `~/.local/bin` — CLI, no desktop needed |
| `claude-code` | [claude.ai/install.sh](https://code.claude.com/docs/en/setup) → `~/.local/bin/claude` (versions in `~/.local/share/claude`) — CLI, no desktop needed. It updates itself, so a re-run leaves it alone. Unticking removes the binary and keeps your login and settings in `~/.claude` |
| `skills` | [Spuppateddu/skills](https://github.com/Spuppateddu/skills) cloned into `~/code/skills` — **left exactly as it is** when a checkout is already there, never pulled. `~/.claude/skills` becomes a link to it (a real folder there is backed up first), so Claude Code loads every skill. `~/.claude/CLAUDE.md` gets one line, `@~/code/skills/global-rules.md`: an import, not a copy, so the rules follow the clone. Unticking removes the link and that line, and keeps the clone |
| `playwright-mcp` | [@playwright/mcp](https://github.com/microsoft/playwright-mcp) through `npx` (brings `nodejs` + `npm`). Desktop: Playwright's own Firefox build + `b-pw-display` → `~/.local/bin` — a visible Firefox window `claude`, `opencode` and `codex` can drive, [below](#a-visible-firefox-for-a-coding-agent-playwright-mcp). Server: a headless Firefox only the agent sees, [below](#a-headless-firefox-on-a-server), plus a `playwright-remote` MCP that drives the Firefox of the PC that ssh'd in, [below](#a-firefox-here-driven-by-an-agent-on-another-host-playwright-remote) |
| `google-chrome` | [Google's apt repo](https://www.google.com/linux/) — the browser only. Firefox stays the default |
| `chrome-headless` | Google Chrome (ticked for you if it isn't) plus the AppArmor profile its sandbox needs and the `b-chrome` helper, [below](#headless-chrome-for-a-coding-agent-b-chrome). No desktop needed |
| `sshd` | Ubuntu repos (`openssh-server`) — opens port 22 for logins *into* this host |
| `docker` | [Docker's apt repo](https://docs.docker.com/engine/install/ubuntu/) — CLI, no desktop needed |
| `lazydocker` | [GitHub release binary](https://github.com/jesseduffield/lazydocker) → `~/.local/bin` — CLI, no desktop needed |

**`sshd`** is the server half of SSH, split out of `basic/20-ssh.sh`. Every
other thing this repo installs affects only this machine; `openssh-server` opens
a port to the network, on a laptop as readily as on a server, so it is a box you
tick rather than a side effect of setting up your environment. **Password logins
are left on**, as Ubuntu ships them: the key `20-ssh` mints is for connecting
**out** and authorizes nothing **in**, so turning them off would leave a host
reachable only from machines that ran `ssh-copy-id`.

**`docker`** installs Docker **CE** on a machine with no Docker at all —
`docker-ce`, `docker-ce-cli`, `containerd.io` and the `buildx` + `compose`
plugins — from Docker's own repo, keyed per Ubuntu codename. Then it enables
`docker.service` and adds you to the `docker` group (which starts working at your
**next login**, or `newgrp docker` now). Note that group is root-equivalent by
design — anyone in it can bind-mount `/` into a container.

A machine that already runs Ubuntu's **`docker.io`** stays on it. That package
used to trail upstream badly and ship no `docker compose`; current Ubuntu carries
Docker 29.x and packages the subcommands separately, so the module just ensures
`docker-compose-v2` + `docker-buildx` are installed and moves on. Swapping a live
daemon for CE would stop every running container, which is your call to make, not
a setup script's.

It is one of the two advanced modules that don't early-exit when already
installed (`chrome-headless` is the other): the service and group checks are the
parts that actually break, both are idempotent, and `./setup.sh` runs the module
regardless. If `docker-compose` (v1),
`docker-doc` or `podman-docker` is installed it stops and tells you what to remove
rather than removing a running daemon for you — they own `/usr/bin/docker` and
would make the CE unpack fail. If Docker hasn't published your codename yet, it
says so and points at `docker.io` + `docker-compose-v2` as the stopgap.

**`lazydocker`** has no apt repo anywhere, so it's the prebuilt release tarball
into `~/.local/bin` — the same path `40-lazygit` falls back to. Because
`./boot.sh` refreshes only lazygit, yazi, opencode and playwright-mcp, **no cron will bump it**; ask for
the upgrade explicitly:

```bash
bash advanced/lazydocker.sh --upgrade    # no-op when already on the newest release
```

### ⌨ Keyboard remaps

Every desktop gets **`keyboard`**, a necessary module. It changes a few keys on
one keyboard, the HHKB, and leaves every other keyboard alone:

- **Caps Lock is Ctrl on every keyboard.** That is not this module: it is
  `setxkbmap -option ctrl:nocaps`, from the i3 config.
- **HHKB Professional HYBRID Type-S → Power, Sleep and Print Screen do nothing.**
  Fn+Esc sends Power, and logind powers the PC off at once on it. Sleep
  suspends at once. Print Screen is SysRq, and Alt+SysRq+B / O reboot or power
  off with no clean shutdown. i3 binds none of the three, so nothing is lost.
- The HHKB has a udev hwdb file in [`keyboard/`](keyboard/), copied to
  `/etc/udev/hwdb.d/`. It matches the board by USB ids (`04fe:0021`) and by
  device name (`HHKB`), so Bluetooth gets it too. Every `*.hwdb` in that folder
  is installed. The kernel does the remap, so it works in X, in a text console
  and in every app.
- The old Epomaker TH66 Pro remap (Left Ctrl → `` ` ``, Fn row → F1–F12) is gone.
  If a PC still has `/etc/udev/hwdb.d/90-ble-epomaker-th66.hwdb`, the module
  deletes it.
- It is live at once: the module runs `systemd-hwdb update` and
  `udevadm trigger`, so there is no reboot and no re-plug.

### 🖐 Trackpad / touchpad gestures

Every desktop gets **`trackpad`** (a necessary module since pinch-to-zoom in
nsxiv needs it), so your trackpad or laptop touchpad gets Mac-like gestures.
They work on any touchpad libinput can read. Only the classic scrolling is
specific to the Apple Magic Trackpad. Everything it installs is in
[`trackpad/`](trackpad/):

- **Classic scrolling — Apple Magic Trackpad only.** libinput turns natural
  scrolling on by default for Apple trackpads — and only for them — so fingers
  up moves the page down, the other way from a mouse wheel. `50-magic-trackpad.conf` goes to
  `/etc/X11/xorg.conf.d/` and sets `NaturalScrolling` to `false`, so fingers up
  scrolls up. It matches the device name `Magic Trackpad`, so every model gets
  it and no other mouse or touchpad is touched.
- **Two-finger swipe → back / forward in Firefox.** Chrome and Brave do this on
  their own. Firefox on X only does it when it reads the trackpad through
  XInput2, which is still opt-in, so the module adds
  `export MOZ_USE_XINPUT2=1` to `~/.xsessionrc`.
- **Three-finger swipe → browser tab.** In Firefox, Chrome or Brave, swipe left
  for the tab on the left and right for the tab on the right (no inverted
  direction). In any other window the swipe does nothing. X gives i3 no
  gestures, so `ble-trackpad-gestures` (in `~/.local/bin`) reads them from
  `libinput debug-events`, and when the focused window is a browser it presses
  `Ctrl+PageUp` / `Ctrl+PageDown` with `xdotool`. It starts at login from
  `~/.config/autostart/ble-trackpad-gestures.desktop`, which i3's
  `dex --autostart` runs. Three-finger up and down swipes are left alone.
  `BLE_SWIPE_THRESHOLD` (default `40`) is how far the fingers must travel
  before a swipe counts.
- **Pinch → zoom in nsxiv.** Spread the fingers to zoom in, close them to zoom
  out: the same script presses nsxiv's `+` / `-`, one step each time the pinch
  grows or shrinks by `BLE_PINCH_STEP` percent (default `125`, a quarter). Only
  nsxiv gets the keys — Firefox already zooms on a pinch by itself through
  `MOZ_USE_XINPUT2`, so the script leaves it alone.
- **Four-finger swipe → fullscreen.** Swipe up and the focused window goes
  fullscreen (`i3-msg fullscreen enable`); swipe down and it comes back. It works
  on any window, not just browsers.
- **Four-finger swipe left / right → workspace.** Swipe left for the workspace on
  the left, right for the one on the right — **on the focused monitor only**
  (`i3-msg workspace prev_on_output` / `next_on_output`). Plain `workspace next`
  walks the workspaces of every monitor, so it jumps to the other screen.
- **Any touchpad, if it counts the fingers.** The script reads every touchpad,
  external or built into a laptop, so the three- and four-finger swipes work on
  any of them — if it can count that many fingers. Most touchpads from the last
  ten years can (ThinkPad Synaptics and Elan ones included). To check yours, run
  `libinput debug-events` and swipe with four fingers: if you see
  `GESTURE_SWIPE_BEGIN … 4`, it works. Classic scrolling stays Magic-Trackpad-only.

Reading gestures needs the **`input` group**, so the module adds you to it. That
lets any program you run read every keyboard and mouse too — the usual price of
any gesture tool on X. Nothing applies until you **log out and back in** (or
reboot): X reads `xorg.conf.d` and `~/.xsessionrc` only when it starts, and a
new group only reaches a new login. After that, a re-run that changes the script
restarts the running copy itself, so a new gesture works at once.

### Headless Chrome for a coding agent: `b-chrome`

**`chrome-headless`** is a separate entry from **`google-chrome`**, so you can
have the browser alone, or the browser plus the parts an AI agent needs. Ticking
`chrome-headless` ticks `google-chrome` too: it can't work without it. Removing
`chrome-headless` keeps the browser; removing `google-chrome` takes the headless
parts with it.

It is in the list for one reason: so an agent — `claude`,
`opencode`, `codex` — can *look at a page* while it works. Start the dev server,
take a screenshot, read the DOM after the JavaScript has run, drive the browser
over the DevTools protocol. No window opens, nothing steals focus, and it works
over ssh and on a server just as well as on the desktop.

The Chrome deb alone does not give you that. `chrome-headless` adds the two
pieces it leaves out:

- **the sandbox.** `kernel.apparmor_restrict_unprivileged_userns` has been on
  since Ubuntu 24.04 and is still on in **26.04**, and Chrome's sandbox is built
  on exactly the unprivileged user namespace that setting forbids. AppArmor
  allows it again only for a binary a profile names. On stock 26.04 the
  `apparmor` package already ships `/etc/apparmor.d/chrome`, so the module
  usually finds the job done and says so; a machine without that file (a
  container, a stripped image) gets one written here — `userns`,
  `flags=(unconfined)`: it confines nothing, it only gives Chrome a name
  AppArmor can grant the namespace to — and loaded. The module reads the
  **sysctl**, never the release number, so this answers for whatever the machine
  actually is. Without it every headless run falls back to `--no-sandbox`.
- **`b-chrome`** ([`chrome-headless/b-chrome`](chrome-headless/b-chrome) in this
  repo, installed into `~/.local/bin` next to `b-idle`), which is what you and
  the agent actually call:

```bash
b-chrome shot http://localhost:3000 /tmp/home.png   # screenshot → prints the path
b-chrome shot http://localhost:3000 --size 390x844  # phone-sized viewport
b-chrome dom  http://localhost:3000                 # rendered DOM, to stdout
b-chrome pdf  file:///tmp/report.html out.pdf       # print to PDF
b-chrome cdp                                        # background browser + DevTools port
b-chrome doctor                                     # installed? sandbox working? cdp up?
b-chrome help
```

Every one-shot run gets a **throwaway profile**, so it never touches the Chrome
you browse with and two agents can run at once without fighting over a lock.
`--wait MS` (default 5000) is how much *page* time scripts get before the DOM is
read; `--timeout S` (default 60) is the real-world clock that kills a run that
hangs.

`b-chrome cdp` is the one that stays up: a headless browser with a DevTools port
bound to **127.0.0.1 only** (that port is unauthenticated remote control of the
browser), printing exactly what a driver needs:

```
port  9222
http  http://127.0.0.1:9222
ws    ws://127.0.0.1:9222/devtools/browser/04d415c4-…
stop  b-chrome cdp stop
```

```js
await puppeteer.connect({ browserURL: 'http://127.0.0.1:9222' })
await chromium.connectOverCDP('http://127.0.0.1:9222')          // Playwright
```

So that those two use **this** Chrome instead of downloading a second copy of it,
the module appends `CHROME_PATH` and `PUPPETEER_EXECUTABLE_PATH` to
`~/.<shell>/<shell>-alias.local` — machine-local and gitignored. Never over a
value you already set, and deleting the line undoes it.

If the sandbox still cannot start (a container, a machine where the AppArmor
profile could not be written), `b-chrome` retries the run with `--no-sandbox` and
**says so on stderr** rather than failing — an agent stays unblocked, and you are
told that isolation is gone. `b-chrome doctor` explains which of those two worlds
you are in.

The apt source `google-chrome` writes is **deb822** (`/etc/apt/sources.list.d/google-chrome.sources`),
at the exact path Chrome's own postinst manages on 26.04: the package rewrites
that same file after the install, so the machine keeps one source for the repo
rather than the duplicate apt complains about at every update. On an older Chrome
deb, which writes a `.list` of its own instead, the module removes its copy after
the install for the same reason.

Two things it deliberately does not do: it never becomes your default browser —
Chrome's deb registers itself as an `x-www-browser` alternative, so the module
reads `xdg-settings get default-web-browser` before installing and puts the old
value back if it changed — and it installs nothing on arm64, where Google
publishes no Linux build (it says so and points at Chromium, which `b-chrome`
also drives).

### A visible Firefox for a coding agent: Playwright MCP

**`playwright-mcp`** is the other way to give an agent a browser. Where
`b-chrome` is headless and scripted, this one opens a **real Firefox window** you
watch while the agent clicks, types and reads the page — through
[Playwright MCP](https://github.com/microsoft/playwright-mcp), which hands the
agent tools like `browser_navigate`, `browser_click`, `browser_type` and
`browser_snapshot`. It is the one to use when you log in by hand first and then
let the agent work in that session (the login lasts until that browser closes).

The module does three things:

- **the browser.** Playwright cannot drive the system Firefox — it needs its own
  patched build in `~/.cache/ms-playwright/`, and the exact revision the current
  `@playwright/mcp@latest` expects. A newer server with an older build fails with
  *Browser "firefox" is not installed*, so `./boot.sh` re-runs
  `npx @playwright/mcp@latest install-browser firefox` too; it downloads only
  when the revision moved. Old revisions are not deleted.
- **the server, in every agent that is here.** The same command,
  `npx -y @playwright/mcp@latest --browser firefox --output-dir ~/.cache/playwright-mcp --isolated`,
  is written into:

  | Agent | Where |
  | --- | --- |
  | Claude Code | `claude mcp add -s user` → `~/.claude.json`, every project |
  | opencode | `"mcp": { "playwright": … }` in `~/.config/opencode/opencode.jsonc` (or `.json`) |
  | Codex | `[mcp_servers.playwright]` in `~/.codex/config.toml` |

  An agent that isn't installed is skipped, never installed for you; tick the
  module again after installing one. An entry you edited is left alone by
  `./boot.sh` and reset by `./setup.sh`, with the old file kept as
  `*.backup.<pid>`. An opencode config with comments can't be read by `jq`, so
  the module prints the block to paste instead of touching it.
- **`--output-dir`.** Without it, every snapshot and screenshot lands in a
  `.playwright-mcp/` folder inside whatever repo the agent runs in, and shows up
  in `git status`. Here it goes to `~/.cache/playwright-mcp`.
  As a backstop, `.playwright-mcp/` also goes into your global git ignore
  (`core.excludesFile`, or `~/.config/git/ignore`), so a server started some
  other way still leaves every repo clean.

Restart the agent after the install — MCP servers load when a session starts.
**Many agents at once.** `--isolated` gives every session its own Firefox
profile, kept in memory and dropped when the browser closes. Two agents can each
have a browser open at the same time; with one profile on disk, Firefox locked it
and the second agent's browser failed to start. The cost: **no saved logins** —
log in again in each new session.
Playwright moves no mouse pointer you can see: it sends events straight to the
page, so you watch fields fill and pages change, not a cursor.

### A headless Firefox on a server

On a server (no monitor, no desktop) the agent still gets its own browser: the
module installs the same Playwright Firefox build and registers it as
`playwright`, with `--headless` instead of a window. The agent sees the page
through snapshots and screenshots; nobody else sees anything. It is the one to
use when the agent only has to check a page by itself.

- **Libraries.** Playwright's Firefox loads GTK 3, ALSA and libXdamage from the
  system, and a bare server has none of them. The module installs
  `libgtk-3-0t64`, `libasound2t64`, `libxdamage1` and `fonts-liberation` (the
  list comes from `ldd` on a fresh Ubuntu 26.04). `./boot.sh` has no sudo, so
  there it only names what is missing; `./setup.sh` installs it. Uninstalling the
  module leaves them, like `nodejs`.
- **Next to `playwright-remote`.** Both MCPs are registered. The note in
  `~/.claude/CLAUDE.md` tells the agent to use `playwright` by default and
  `playwright-remote` when you want to watch it work.
- **Older servers.** A server that had only `playwright-remote` still counts as
  installed; the next `./boot.sh` or `./setup.sh` adds the browser and the
  `playwright` entry.

### A Firefox here, driven by an agent on another host: playwright-remote

For a coding agent that runs on a headless box you ssh into, while the Firefox
window it drives opens on **your** screen. One module, `playwright-mcp`, does
the right half on each side, by profile:

- **your desktop**: next to the local setup above, it installs `b-pw-display`. Run
  `b-pw-display <user>@<host>` instead of plain `ssh`. It starts a headed
  Playwright Firefox server on `127.0.0.1:9323/firefox`, then ssh's in with
  `-R 9323:127.0.0.1:9323`, so the host sees that port as its own. Leave the ssh
  session and the server stops. `b-pw-display --status` says if it is up.
- **the host** (server profile): next to its own headless Firefox
  ([above](#a-headless-firefox-on-a-server)), it registers an MCP named
  `playwright-remote` that runs `@playwright/mcp@latest --endpoint ws://127.0.0.1:9323/firefox`
  in every agent that is installed (Claude Code, opencode, Codex), and adds a
  marked block to `~/.claude/CLAUDE.md`. That block tells every session on the
  host which browser to use and, when the tunnel is down, to ask you to
  reconnect with `b-pw-display` — or to install `playwright-mcp` on your PC.

The tunnel opens only when you use `b-pw-display`: whoever is logged in on the
host while it is up can drive that Firefox, so use it on hosts you trust.

Things to know:

- **Versions.** Both sides run `@playwright/mcp@latest`, so client and server
  Playwright match. If a release lands between the two starts you get
  *Playwright version mismatch* — reconnect and restart the agent.
- **One PC at a time per host.** The port is fixed, so a second `b-pw-display`
  into the same host fails with *remote port forwarding failed*. Another port:
  `PW_DISPLAY_PORT=9324` on both sides (re-run the host module with it set).
- **No saved logins.** The server starts a fresh Firefox each time, as the local
  setup does. Snapshots and screenshots stay on the host,
  in `~/.cache/playwright-mcp`.

## Shared library

Six files, all sourced — never run. `lib/common.sh` holds what a **module**
needs, `lib/fonts.sh` what the two modules that render text need and
`lib/settings.sh` what the one that applies your choices needs; the other three
hold what an **entry script** needs, which is what lets `setup.sh` and `boot.sh`
be thin wrappers over the same modules instead of two copies of the same loop.

| `lib/common.sh` | What it does |
| --- | --- |
| `step` / `ok` / `skip` / `warn` / `fail` / `title` | colored output |
| `run` | execute, or just print under `--dry-run` |
| `has_cmd`, `can_sudo`, `require_apt` | environment probes |
| `is_desktop` / `is_server` / `require_desktop` / `profile_label` | desktop-vs-server profile |
| `config_write` | write a config file — `--seed` for one that becomes yours, `--if-missing` for one only created when absent, plain for one the repo owns; skips an identical file, backs up what it replaces |
| `write_gen` / `drop_gen` | write (or remove) a file this repo owns **whole** — no backup, because nothing you wrote is ever in it. `config_write` is for files a person may have edited; these are for generated ones. Both set `GEN_CHANGED` |
| `ensure_line` | append a line to a file unless it is already there — the insert half of "create what is missing" |
| `force_config` / `want_upgrade` | what this mode is allowed to do (set from `BLE_MODE`) |
| `BLE_SHELL` / `remember_shell` / `other_shell` | which shell owns the login shell — read back from `~/.cache/best-linux-environment/shell`, zsh when never asked |
| `apt_ensure`, `apt_refresh`, `apt_installed`, `apt_has_candidate`, `apt_repo_add` | apt |
| `apt_app_module` | the whole body of a one-package module (`apt_app_module arandr "ARandR" --desktop`) |
| `arch_pick`, `gh_latest_tag`, `gh_newer_tag`, `have_local_bin`, `install_tarball_bin` | resolving, installing and upgrading prebuilt GitHub release downloads |
| `clone_or_pull`, `link`, `xsessionrc_export` | git checkouts, symlinks, session-wide env vars |

| `lib/fonts.sh` | What it does |
| --- | --- |
| `fonts_load` | parse `fonts.local` into `BLE_SIZE_*` — read as data, never sourced, so a typo costs one warned line and not the run |
| `BLE_SIZE_*` | this machine's sizes, empty where the file sets none |
| `BLE_FONT_FAMILY_TEXT` | the one text family of the whole desktop |
| `fonts_int` | a size plus an offset, rounded — for the px surfaces |

| `lib/settings.sh` | What it does |
| --- | --- |
| `settings_load` | parse `settings.local` into `BLE_EDITOR`, the colours… — read as data, never sourced, same as `fonts.sh` |
| `settings_validate` | drop a value that would break the file it is written into (a colour that isn't a number, a relative agent folder) — one bad line, not the run |
| `settings_seed` | put `settings.local` there when it isn't, from its committed `.example`, and an empty `aliases.local` |
| `settings_fill` | append to an existing `settings.local` each live key of the example it lacks, with its comments; a commented-out key counts as there |
| `roll_prompt_colors` | pick the two prompt colours, once — never equal, never the same hue family |
| `roll_color` | pick one colour for a surface of its own (the terminal cursor, the i3 window) — no pairing rule |
| `BLE_COLOR_KEYS` | every key holding a colour (xterm-256 number or `#rrggbb`): validated, rolled and written back together |
| `color_name` / `color_fallback8` / `color_zsh_name` | a colour's word, its nearest ANSI colour for an 8-colour terminal, and zsh's spelling of that |
| `color_hex` | the `rrggbb` an xterm-256 number paints (a `#rrggbb` comes back as is), prefix-less — `#` for i3, `0x` for Alacritty |
| `color_to256` / `color_sgr` | a colour as its nearest xterm-256 number, and as the SGR parameters that paint it (`38;5;N` or `38;2;R;G;B`) |

| `lib/registry.sh` | What it does |
| --- | --- |
| `registry_load` | parse `modules.conf`, dropping `gui` entries on a server |
| `mod_indices` / `mod_index_of` | find entries by tier or by id |
| `mod_installed` | evaluate an entry's `check` column (`cmd:` / `apt:` / `link:` / `script`) |
| `mod_apt_packages` | the packages an entry names, for batching the mass install |
| `mod_run` | carry out an entry's actions (`apt:` / `run:` / `tool:`) in order |

| `lib/ui.sh` | What it does |
| --- | --- |
| `chk_reset` / `chk_add` | build a list |
| `checklist` | draw it and drive it, **any number ticked** — arrows, space, `a`, `n`, enter; takes the defaults with no terminal |
| `radiolist` | the same list, **exactly one ticked** — arrows move the dot, enter confirms. Only the shell question uses it |
| `chk_picked` / `chk_count` | read the answers back (after `radiolist`, `chk_picked` prints exactly one index) |

| `lib/runner.sh` | What it does |
| --- | --- |
| `self_update` | `git pull` this repo and re-exec the new entry script |
| `install_cron` / `cron_installed` / `cron_stale` / `trim_boot_log` | the `@reboot` cron and its log |
| `finish` | the closing summary + exit code both scripts end on |

**`BLE_MODE`** is the one switch, and it has two values, one per entry script:
`setup` (rewrite config the repo owns — the reset — and move versions forward)
and `boot` (move versions forward, rewrite nothing you own). Modules never test
it directly: they call `config_write` (which reads it) or ask `want_upgrade`.
Adding a config file to a module is one call and it behaves correctly in both for
free.

There is no second switch and no "don't ask" flag, because nothing below the
entry script asks anything. `basic/10-tools.sh` hands every config repo's own
installer `/dev/null` for stdin unconditionally, and passes vim's answer down as
`--languages=…` — so a question can't appear halfway through a run, and
`boot.sh` can't hang on one.

`apt_ensure` self-heals a freshly-added third-party repo: if a package has no
install candidate it refreshes the apt index once and re-scans before giving up,
so apps like Brave and TablePlus install on the first run instead of being
skipped against a stale index.

## Tests

```bash
./tests/run.sh          # shellcheck + unit tests, seconds — after every change
./tests/run.sh e2e      # the real ./setup.sh in a fresh Ubuntu 26.04 container, minutes
./tests/run.sh all      # both
```

Everything runs in Docker (`./setup.sh only docker`), so this machine is never touched.
The unit tests (`tests/unit/*.bats`) fake apt, dpkg and sudo. The e2e test runs
`./setup.sh` three times in one container: install an app, untick and uninstall it,
re-run and change nothing. It answers the lists with `BLE_ANSWERS=FILE`, one
`HEADING-GLOB | ROW-GLOB` per line (`| -` ticks none); see `lib/ui.sh`.

## Notes

- **Nothing is reinstalled.** apt packages are checked with `dpkg` first; each
  app/module self-skips when already present.
- **Nothing is rewritten for the sake of it.** A config file whose content
  already matches is left byte-identical — no write, no backup, no mtime change
  — which is what keeps the boot cron from dropping a copy of everything into
  `$HOME` at every boot.
- **Config repos are pulled, then reloaded.** On every `./boot.sh` — so at every
  boot — each cloned `~/.zsh`, `~/.bash`, `~/.vim`, `~/.tmuxrc`, `~/.temps`,
  `~/.alacritty`, `~/.i3rc` is `git pull`ed and its own `install.sh` re-applied,
  live where possible: tmux via `source-file`, i3 via `i3-msg reload`, alacritty
  auto-reloads, and `boot.sh` re-runs those two itself for the repos whose
  installer didn't need to. A shell can't reload itself once it exists, so a new
  `zshrc`/`bashrc` applies to the next terminal you open; vim loads on next
  launch. This is also the step that keeps the two shell configs from fighting:
  the one that doesn't own your login shell is re-applied with
  `--no-login-shell`, so no boot ever changes which shell you log in with.
- Third-party repos resolve the Ubuntu release at runtime (`lsb_release`), so
  nothing is hardcoded to a codename. If MEGA hasn't published an `xUbuntu_26.04`
  build yet, the `megacmd` module warns and points to the manual `.deb`.
- **A failing module doesn't stop the run.** Every module and app
  is allowed to fail on its own — a download that 404s, a repo that's briefly
  offline — and the rest still install. The names of whatever failed are listed
  at the end and the run exits non-zero, so `./setup.sh && …` still tells the
  truth; re-run to retry just those.
- Everything is safe to re-run.

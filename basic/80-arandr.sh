#!/usr/bin/env bash
# ARandR — GUI for xrandr (monitor layout/arrangement). In the Ubuntu repos.
# Plus b-max-hz: every monitor at its best standard resolution and highest refresh
# rate. X may start a monitor below both, and ARandR cannot pick a refresh rate.
# Plus b-primary-monitor: on a laptop, an external monitor is primary (DP before
# HDMI), laptop screen last.
# Plus b-monitor-layout, the one i3 runs (~/.i3rc/11-monitor-layout.local): at login
# it restores the layout saved for these monitors, or uses the two scripts above
# for monitors it has never seen; then it saves every change.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/max-hz/b-max-hz"
PRIMARY_SRC="$REPO/primary-monitor/b-primary-monitor"
LAYOUT_SRC="$REPO/monitor-layout/b-monitor-layout"
I3="$HOME/.i3rc"

apt_app_module arandr "ARandR" --desktop

# ── b-max-hz, b-primary-monitor, b-monitor-layout ─────────────────────────────────────────────────────────────────
run chmod +x "$SRC"
link "$SRC" "$HOME/.local/bin/b-max-hz"
run chmod +x "$PRIMARY_SRC"
link "$PRIMARY_SRC" "$HOME/.local/bin/b-primary-monitor"
run chmod +x "$LAYOUT_SRC"
link "$LAYOUT_SRC" "$HOME/.local/bin/b-monitor-layout"

if [[ ! -d "$I3" ]]; then
    skip "No ~/.i3rc — nothing runs b-monitor-layout at login. Run it by hand."
    exit 0
fi
# b-monitor-layout runs these two now.
for old in "$I3/11-primary-monitor.local" "$I3/11-max-hz.local"; do
    if [[ -e "$old" ]]; then
        run rm -f "$old"
        ok "removed ${old/#$HOME/\~} (b-monitor-layout runs it now)"
    fi
done
# exec_always: at login it restores; at an i3 restart it only saves, since the
# session's watcher is already running.
write_gen "$I3/11-monitor-layout.local" <<'EOF'
# Written by best-linux-environment (basic/80-arandr.sh). Do NOT edit: every
# run rewrites it. At login: the saved layout for these monitors, or the best
# resolution and refresh rate for new ones. Then every change is saved.
exec_always --no-startup-id ~/.local/bin/b-monitor-layout
EOF
# The running session too: reload alone does not run exec_always.
if [[ "$DRY_RUN" != true ]] && has_cmd i3-msg && i3-msg -t get_version >/dev/null 2>&1; then
    [[ "$GEN_CHANGED" != true ]] || i3-msg reload >/dev/null
    # One string: i3-msg would take a bare --no-startup-id as its own option.
    i3-msg "exec --no-startup-id $HOME/.local/bin/b-monitor-layout" >/dev/null \
        && ok "The monitor layout is now remembered (b-monitor-layout)."
fi
exit 0

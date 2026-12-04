#!/usr/bin/env bash
# Firefox from Mozilla's apt repo, never Ubuntu's snap: the snap replaces
# XCURSOR_PATH, so ~/.icons drops out and the cursor theme breaks, unfixably.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

title "Firefox"
require_desktop "Firefox"

# The unpacked application dir is the one unambiguous "this is the deb" marker:
# Ubuntu's transitional package ships only a /usr/bin/firefox shim.
firefox_is_deb() { [[ -x /usr/lib/firefox/firefox ]]; }

# ── 1. Mozilla apt repo ──────────────────────────────────────────────────────
apt_repo_add mozilla \
    "https://packages.mozilla.org/apt/repo-signing-key.gpg" \
    "deb [signed-by=/usr/share/keyrings/mozilla.gpg] https://packages.mozilla.org/apt mozilla main"

# Not optional: the transitional deb's epoch sorts above Mozilla's version, so
# apt would "upgrade" back to the snap. Named packages, never `Package: *`.
PIN_FILE="/etc/apt/preferences.d/mozilla"
PIN_PACKAGES="firefox firefox-l10n-* firefox-esr firefox-esr-l10n-*"
# Test the exact line, so any other pin in that file is rewritten. -F is
# load-bearing: as a regex the `*` never matches the literal one in the file.
if [[ -f "$PIN_FILE" ]] && grep -Fqx "Package: $PIN_PACKAGES" "$PIN_FILE"; then
    skip "apt pin for packages.mozilla.org already in place."
elif [[ "$DRY_RUN" == true ]]; then
    printf '%s  would write:%s Pin-Priority 1000 (%s) → %s\n' "$C_DIM" "$C_OFF" "$PIN_PACKAGES" "$PIN_FILE"
elif ! can_sudo; then
    warn "sudo unavailable — could not write $PIN_FILE."
else
    step "Pinning Firefox from packages.mozilla.org above the Ubuntu archive"
    printf 'Package: %s\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' "$PIN_PACKAGES" \
        | sudo tee "$PIN_FILE" >/dev/null
    ok "apt pin written."
fi

# ── 2. Install the deb ───────────────────────────────────────────────────────
# Not apt_ensure: the transitional package is *also* called `firefox`.
if firefox_is_deb; then
    skip "Firefox deb already installed ($(firefox --version 2>/dev/null || echo present))."
elif [[ "$DRY_RUN" == true ]]; then
    printf '%s  would install:%s firefox (from packages.mozilla.org)\n' "$C_DIM" "$C_OFF"
elif ! can_sudo; then
    warn "sudo unavailable (non-interactive) — skipped the Firefox deb install."
    warn "Run ./setup.sh from a terminal to pick it up."
else
    apt_refresh
    step "Installing Firefox from packages.mozilla.org"
    # --allow-downgrades is mandatory: the epoch makes apt read this swap as a
    # downgrade, and `-y` alone hard-refuses one, aborting the module.
    sudo apt-get install -y --allow-downgrades firefox
    firefox_is_deb && ok "Firefox deb installed." \
        || warn "Install ran but /usr/lib/firefox is missing — check apt output above."
fi

# ── 3. Which profile opens ───────────────────────────────────────────────────
# Since 67 each install claims a dedicated profile ([Install*] in installs.ini).
# MOZ_LEGACY_PROFILES=1 makes profiles.ini's Default=1 the one that opens, and
# ~/.firefox/install.sh writes its prefs into that same profile.
xsessionrc_export MOZ_LEGACY_PROFILES 1
if [[ "$XSESSIONRC_CHANGED" == true ]]; then
    warn "Takes effect at the next login. If you start Firefox before then and it"
    warn "comes up empty, it made a dedicated profile — repoint it with:"
    warn "  sed -i 's/^Default=.*default-release\$/Default=<your-profile>/' \\"
    warn "    ~/.mozilla/firefox/profiles.ini ~/.mozilla/firefox/installs.ini"
fi

# ── 4. Remove the snap ───────────────────────────────────────────────────────
# Ubuntu ships Firefox as a snap; with the deb in place it is only a second
# launcher. Destructive — `snap remove` takes ~/snap/firefox too, so a snap that
# holds a profile is left alone.
if ! has_cmd snap || ! snap list firefox >/dev/null 2>&1; then
    skip "No Firefox snap installed."
elif ! firefox_is_deb; then
    warn "Leaving the Firefox snap in place — the deb isn't installed yet."
elif [[ -f "$HOME/snap/firefox/common/.mozilla/firefox/profiles.ini" ]]; then
    warn "Leaving the Firefox snap in place — it holds a profile in ~/snap/firefox."
    warn "Copy what you need, then: sudo snap remove firefox"
elif ! can_sudo && [[ "$DRY_RUN" != true ]]; then
    warn "sudo unavailable — Firefox snap left installed."
else
    step "Removing the Firefox snap"
    run sudo snap remove firefox || warn "Could not remove the Firefox snap."
fi

# Report the wiring rather than doing it, so a run that installed the browser
# but never reached the config repo doesn't look complete (as in 52-alacritty.sh).
repo="$HOME/.firefox"
if [[ -x "$repo/install.sh" ]]; then
    skip "Prefs, add-ons and key bindings belong to ~/.firefox/install.sh (run by 10-tools.sh)."
elif [[ -d "$repo" ]]; then
    warn "~/.firefox has no install.sh — nothing configured. Update it:  bash basic/10-tools.sh firefox"
else
    warn "Config repo ~/.firefox not cloned yet — browser installed, nothing configured."
    warn "Get the config: ./setup.sh  (tick firefox in the core list)"
fi

ok "Firefox ready."

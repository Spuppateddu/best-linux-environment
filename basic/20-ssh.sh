#!/usr/bin/env bash
# The SSH client half (connecting OUT) plus a default ed25519 key, minted without
# a passphrase because this runs unattended. The server half is in advanced/.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

title "SSH client"

# The `ssh` metapackage pulls the server in too, so ask for the client by name.
# A host with the metapackage is already satisfied and loses nothing.
apt_ensure openssh-client

if has_cmd ssh; then
    ok "ssh ready — $(ssh -V 2>&1)."
else
    warn "ssh not on PATH — check the apt output above."
fi

# ── default key ──────────────────────────────────────────────────────────────
key="$HOME/.ssh/id_ed25519"
if [[ -f "$key" ]]; then
    skip "SSH key already present ($key) — left untouched."
elif ! has_cmd ssh-keygen; then
    warn "ssh-keygen missing — skipping key generation."
else
    step "Generating a default ed25519 key ($key)"
    run mkdir -p "$HOME/.ssh"
    run chmod 700 "$HOME/.ssh"
    run ssh-keygen -q -t ed25519 -f "$key" -N '' -C "$(id -un)@$(uname -n)"
    ok "Key generated — public half:"
    [[ "$DRY_RUN" == true ]] || printf '  %s\n' "$(cat "$key.pub")"
fi


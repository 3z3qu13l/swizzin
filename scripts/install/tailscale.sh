#!/bin/bash
# Tailscale installer: joins the server to the admin's tailnet, from Tailscale's own apt repository

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

keyring=/usr/share/keyrings/tailscale-archive-keyring.gpg
repo="https://pkgs.tailscale.com/stable/$(_os_distro)"
codename=$(_os_codename)

echo_progress_start "Adding the Tailscale repository"
apt_key_install "${repo}/${codename}.noarmor.gpg" "$keyring" || {
    echo_error "The Tailscale signing key could not be downloaded"
    exit 1
}
echo "deb [signed-by=${keyring}] ${repo} ${codename} main" > /etc/apt/sources.list.d/tailscale.list
apt_pin_origin tailscale pkgs.tailscale.com 'tailscale*'
echo_progress_done "Repository added"
apt_update
apt_install tailscale

if ! systemctl enable -q --now tailscaled >> "$log" 2>&1; then
    echo_error "Tailscale did not start (journalctl -u tailscaled)"
    exit 1
fi

# true while the node has never logged in or was logged out; a node logged in, even stopped (tailscale down), is left alone
function _tailscale_needs_login() {
    tailscale status --json 2> /dev/null | grep -qE '"BackendState": "(NeedsLogin|NoState)"'
}

# without a key, no up: the pending login link would be readable by every local account (tailscale status), and
# whoever opens it first adds the server to their tailnet
if _tailscale_needs_login && [[ -n $TAILSCALE_AUTHKEY ]]; then
    echo_progress_start "Joining the tailnet with TAILSCALE_AUTHKEY"
    # in a root-only file: a key on the command line shows in ps to every local account
    keyfile=$(mktemp)
    tmp_cleanup_add "$keyfile"
    printf '%s' "$TAILSCALE_AUTHKEY" > "$keyfile"
    # --reset: SSH, exit node and routes off whatever an earlier install left; --accept-dns=false keeps the server's DNS
    if tailscale up --reset --accept-dns=false --timeout=60s --auth-key="file:${keyfile}" >> "$log" 2>&1; then
        echo_progress_done "Joined"
    else
        echo_warn "Tailscale did not join within 60 s (refused key, or device approval pending), see $log"
    fi
    rm -f "$keyfile"
fi

touch /install/.tailscale.lock
echo_success "Tailscale installed"
if _tailscale_needs_login; then
    echo_info "Log this server in to your tailnet: run tailscale up --reset --accept-dns=false, then open the link it prints"
fi

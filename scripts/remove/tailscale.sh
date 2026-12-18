#!/bin/bash
# Tailscale remover

# the node's identity stays unless the master asks; TAILSCALE_PURGE=yes answers without a question. Purging the
# tailscale package deletes /var/lib/tailscale, so a kept node only gets the package removed
if ask_purge tailscale "Log this server out of the tailnet and delete its Tailscale state in /var/lib/tailscale?"; then
    # logout frees the device in the admin console; a node already logged out only gets an error in the log
    # shellcheck disable=SC2154 # log is exported by globals.sh
    systemctl start tailscaled 2> /dev/null && timeout 30 tailscale logout >> "$log" 2>&1
    apt_remove --purge tailscale
    rm -rf /var/lib/tailscale
else
    apt_remove tailscale
    echo_info "Tailscale's state stays in /var/lib/tailscale: a new install joins the tailnet as the same machine, which stays in its admin console until then"
fi
# the keyring package comes with tailscale and holds the same keyring file as the install's
apt_remove --purge tailscale-archive-keyring
rm -f /etc/apt/sources.list.d/tailscale.list /etc/apt/preferences.d/swizzin-tailscale /usr/share/keyrings/tailscale-archive-keyring.gpg
rm -f /install/.tailscale.lock

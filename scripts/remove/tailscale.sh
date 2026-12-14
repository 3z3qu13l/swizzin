#!/bin/bash
# Tailscale remover

# logout frees the device in the admin console; a node already logged out only gets an error in the log
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl start tailscaled 2> /dev/null && timeout 30 tailscale logout >> "$log" 2>&1
# the keyring package comes with tailscale and holds the same keyring file as the install's
apt_remove --purge tailscale tailscale-archive-keyring
rm -f /etc/apt/sources.list.d/tailscale.list /usr/share/keyrings/tailscale-archive-keyring.gpg
rm -rf /var/lib/tailscale
rm -f /install/.tailscale.lock

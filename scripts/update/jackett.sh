#!/bin/bash
# Jackett's admin password was set by a request that always failed, and Jackett listened on every address behind nginx
# too, so anyone reaching port 9117 had its config and API key. A Jackett still without a password gets the master's,
# and, behind nginx, 127.0.0.1 only. Done once: a Jackett with a password is left as its admin set it
[[ -f /install/.jackett.lock ]] || exit 0
#shellcheck source=sources/functions/jackett
. /etc/swizzin/sources/functions/jackett
master=$(_get_master_username)
config=$(jackett_config)
[[ -f $config ]] || exit 0
[[ -n $(runuser -u "$master" -- jq -r '.AdminPassword // ""' "$config") ]] && exit 0

active=$(systemctl is-active jackett@"$master")
systemctl stop jackett@"$master"
if jackett_set_password "$(_get_user_password "$master")"; then
    echo_info "Jackett's admin password is now the master password"
    if [[ -f /etc/nginx/apps/jackett.conf ]] && _jackett_set '.AllowExternal = false'; then
        echo_info "Jackett now listens on 127.0.0.1 only: reach it through nginx, on /jackett/"
    fi
fi
[[ $active == active ]] && systemctl start jackett@"$master"
exit 0

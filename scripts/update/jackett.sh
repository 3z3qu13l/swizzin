#!/bin/bash
# Jackett's admin password was set by a request that always failed, and Jackett listened on every address behind nginx
# too, so anyone reaching port 9117 had its config and API key. A Jackett still without a password gets the master's,
# and, behind nginx, 127.0.0.1 only. Done once (swizdb jackett/login-migrated): a Jackett with a password is left as its
# admin set it, and so is one whose admin removes it later
[[ -f /install/.jackett.lock ]] || exit 0
#shellcheck source=sources/functions/jackett
. /etc/swizzin/sources/functions/jackett
master=$(_get_master_username)
config=$(jackett_config)
[[ -f $config ]] || exit 0
swizdb get jackett/login-migrated > /dev/null 2>&1 && exit 0
if [[ -n $(runuser -u "$master" -- jq -r '.AdminPassword // ""' "$config") ]]; then
    swizdb set jackett/login-migrated 1
    exit 0
fi

active=$(systemctl is-active jackett@"$master")
systemctl stop jackett@"$master"
if jackett_set_password "$(_get_user_password "$master")"; then
    swizdb set jackett/login-migrated 1
    echo_info "Jackett's admin password is now the master password"
    if [[ -f /etc/nginx/apps/jackett.conf ]] && _jackett_set '.AllowExternal = false'; then
        echo_info "Jackett now listens on 127.0.0.1 only: reach it through nginx, on /jackett/"
    fi
fi
[[ $active == active ]] && systemctl start jackett@"$master"
exit 0

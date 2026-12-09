#!/bin/bash
# Tautulli used to be installed without a login, open to the network or behind nginx without a password. It gets the
# master's login when it has none, or still has the random one Tautulli 2.19 sets and only writes in its log. Done once
# (swizdb tautulli/login-migrated), so that a login the admin turns off later is left off
[[ -f /install/.tautulli.lock ]] || exit 0
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli
[[ -f $tautulli_config ]] || exit 0
swizdb get tautulli/login-migrated > /dev/null 2>&1 && exit 0
password=$(sed -n 's/^http_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
generated=$(sed -n 's/^http_generated_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
if [[ -n $password && $password != "$generated" ]]; then
    swizdb set tautulli/login-migrated 1
    exit 0
fi

master=$(_get_master_username)
active=$(systemctl is-active tautulli)
systemctl stop tautulli
if tautulli_set_password "$master" "$(_get_user_password "$master")"; then
    swizdb set tautulli/login-migrated 1
    echo_info "Tautulli's login is now ${master}, with the master password"
fi
[[ $active == active ]] && systemctl start tautulli
exit 0

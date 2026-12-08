#!/bin/bash
# Tautulli used to be installed without a login, open to the network or behind nginx without a password. It gets the
# master's login when it has none, or still has the random one Tautulli 2.19 sets and only writes in its log
[[ -f /install/.tautulli.lock ]] || exit 0
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli
[[ -f $tautulli_config ]] || exit 0
password=$(sed -n 's/^http_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
generated=$(sed -n 's/^http_generated_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
[[ -n $password && $password != "$generated" ]] && exit 0

master=$(_get_master_username)
active=$(systemctl is-active tautulli)
systemctl stop tautulli
if tautulli_set_password "$master" "$(_get_user_password "$master")"; then
    echo_info "Tautulli's login is now ${master}, with the master password"
fi
[[ $active == active ]] && systemctl start tautulli
exit 0

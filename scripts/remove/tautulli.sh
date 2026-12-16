#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit tautulli
rm -rf /opt/.venv/tautulli
# the other Python apps keep their venvs there
rmdir --ignore-fail-on-non-empty /opt/.venv 2> /dev/null
# its settings, Plex token and watch history stay in its folder, with the account that owns them, unless the master
# asks; TAUTULLI_PURGE=yes answers without a question
if ask_purge tautulli "Delete Tautulli's settings and watch history in /opt/tautulli?"; then
    rm_owned_dir /opt/tautulli
    uid=$(id -u tautulli 2> /dev/null) && ((uid < 1000)) && userdel tautulli >> "$log" 2>&1
else
    echo_info "Tautulli stays in /opt/tautulli, its settings and watch history included: a new install uses them again"
fi
rm /install/.tautulli.lock
rm -f /etc/nginx/apps/tautulli.conf
nginx_reload

#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# its Plex token and watch history are in its folder. TAUTULLI_PURGE=yes answers without a question
remove_app tautulli Tautulli "settings and watch history" /opt/tautulli -
python3_venv_remove tautulli
# the account stays with the files it owns
if [[ ! -d /opt/tautulli ]] && uid=$(id -u tautulli 2> /dev/null) && ((uid < 1000)); then
    userdel tautulli >> "$log" 2>&1
fi

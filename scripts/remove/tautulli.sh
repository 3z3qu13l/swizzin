#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit tautulli
rm -rf /opt/tautulli
rm -rf /opt/.venv/tautulli
# the other Python apps keep their venvs there
rmdir --ignore-fail-on-non-empty /opt/.venv 2> /dev/null
# only Tautulli installs pyenv now, but older installs built other apps' venvs on its Python
grep -qs '^home = /opt/pyenv/' /opt/.venv/*/pyvenv.cfg || pyenv_remove
uid=$(id -u tautulli 2> /dev/null) && ((uid < 1000)) && userdel tautulli >> "$log" 2>&1
rm /install/.tautulli.lock
rm -f /etc/nginx/apps/tautulli.conf
nginx_reload

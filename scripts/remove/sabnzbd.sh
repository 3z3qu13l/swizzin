#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

user=$(_get_master_username)
# SABNZBD_PURGE=yes answers without a question
remove_app sabnzbd SABnzbd "queue, history and settings" "/home/${user}/.config/sabnzbd" "$user" /opt/sabnzbd
python3_venv_remove sabnzbd

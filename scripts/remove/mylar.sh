#!/bin/bash
# Mylar removal for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

master=$(_get_master_username)
# MYLAR_PURGE=yes answers without a question
remove_app mylar Mylar "database and settings" "/home/${master}/.config/mylar" "$master" /opt/mylar
python3_venv_remove mylar

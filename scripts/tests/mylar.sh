#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar

check_service "mylar" || BAD=true
# nginx/mylar.sh writes the port from a variable, so get_port cannot read it there. Not curled: behind nginx
# Mylar answers under /mylar only, and check_nginx queries that
if ! port=$(mylar_port "$(_get_master_username)"); then
    echo_warn "Couldn't read Mylar's port"
    BAD=true
else
    check_port "$port" || BAD=true
    check_login_guard "Mylar" "$port" || BAD=true
    # its own login (the master's, set by the install), asked on its own port too. At its http_root
    root=$(_as_user "$(_get_master_username)" sed -n 's/^http_root = //p' "/home/$(_get_master_username)/.config/mylar/config.ini" 2> /dev/null | head -1)
    check_login_asked "Mylar" "$(local_base_url "$port" "$root")home" login || BAD=true
fi
check_nginx "mylar" || BAD=true

evaluate_bad "mylar"

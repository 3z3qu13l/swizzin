#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "mylar" || BAD=true
mylar_owner="$(swizdb get mylar/owner)"
# nginx/mylar.sh writes the port from a variable, so get_port cannot read it there. Not curled: behind nginx
# Mylar answers under /mylar only, and check_nginx queries that
port="$(sed -rn 's|http_port = (.*)|\1|p' "/home/${mylar_owner}/.config/mylar/config.ini")"
check_port "$port" || BAD=true
check_nginx "mylar" || BAD=true

evaluate_bad "mylar"

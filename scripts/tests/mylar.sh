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
if ! port=$(mylar_port "$(swizdb get mylar/owner)"); then
    echo_warn "Couldn't read Mylar's port"
    BAD=true
elif ! check_port "$port"; then
    BAD=true
fi
check_nginx "mylar" "" "$(swizdb get mylar/owner)" || BAD=true

evaluate_bad "mylar"

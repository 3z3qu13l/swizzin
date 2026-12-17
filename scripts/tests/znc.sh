#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "znc" || BAD=true

# the first listener only: a config can have several
port=$(grep -i -m1 "Port =" /home/znc/.znc/configs/znc.conf | awk '{print $3}')
check_port "$port" || BAD=true

evaluate_bad "znc"

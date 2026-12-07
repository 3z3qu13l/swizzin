#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "quasselcore" || BAD=true
port=$(sed -n "s/^PORT=[\"']\?\([0-9]\+\).*/\1/p" /etc/default/quasselcore 2> /dev/null | tail -n1)
check_port "${port:-4242}" || BAD=true

evaluate_bad "quassel"

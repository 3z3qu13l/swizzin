#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

if [[ -z $1 ]]; then
    echo_error "Need a parameter..."
    exit 1
fi

# run all functions, if one fails, mark as bad
check_service "$1" || BAD="true"
check_port "$1" || BAD="true"
check_port_curl "$1" || BAD="true"
# nginx asks these no site password: their own login (Ombi's once its admin exists)
open=()
case $1 in
    calibreweb | ombi | tautulli) open=(--open) ;;
esac
check_nginx "${open[@]}" "$1" || BAD="true"

evaluate_bad "$1"

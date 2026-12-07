#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# The web UI listens on the server's address, not 127.0.0.1, and has no nginx conf.
check_service "resilio-sync" || BAD=true
port=$(sed -n 's/.*"listen" *: *"[^"]*:\([0-9]*\)".*/\1/p' /etc/resilio-sync/config.json)
check_port "${port:-8888}" || BAD=true

evaluate_bad "btsync"

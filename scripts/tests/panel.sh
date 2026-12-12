#!/usr/bin/env bash
# The panel is no longer installed: its service only, while a server still runs it (goes with scripts/remove/panel.sh)

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "panel" || BAD=true

evaluate_bad "panel"

#!/bin/bash
# netronome upgrader
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
upgrade_peruser_app netronome autobrr/netronome

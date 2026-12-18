#!/bin/bash
# Makes the master Navidrome's admin when it still has none, while Navidrome runs; a server where it has one only gets
# the mark navidrome_create_admin leaves. Until then it stays behind the site password, or on 127.0.0.1 without nginx.
# The retry the install points to ("run box update"), and the fix for older installs, open to the network
[[ -f /install/.navidrome.lock ]] || exit 0
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome
[[ -f $(navidrome_dir)/.swizzin-open ]] && exit 0
# shellcheck disable=SC2119 # its arguments are optional, none needed here
systemctl -q is-active navidrome && navidrome_create_admin
navidrome_publish
exit 0

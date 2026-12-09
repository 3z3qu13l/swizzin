#!/bin/bash
# Navidrome used to be installed with no account, open to the network: its first visitor became its admin. The master
# is made its admin when it still has none, while Navidrome runs; a server where it has one only gets the mark
# navidrome_create_admin leaves. Until then it stays behind the site password, or on 127.0.0.1 without nginx
[[ -f /install/.navidrome.lock ]] || exit 0
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome
[[ -f $(navidrome_dir)/.swizzin-open ]] && exit 0
systemctl -q is-active navidrome && navidrome_create_admin
navidrome_publish
exit 0

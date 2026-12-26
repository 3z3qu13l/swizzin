#!/bin/bash
# rTorrent's and FileBrowser Quantum's units written before NoNewPrivileges: a drop-in adds it, applied at their next
# start (no restart here, it would stop the downloads). The other apps' units get it at install only. Never over a
# NoNewPrivileges= the admin set, in the unit or any drop-in of it or of an instance

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

reload=
for unit in rtorrent@ filebrowserquantum; do
    [[ -f /install/.${unit%@}.lock ]] && unit_dropin "$unit" nnp NoNewPrivileges NoNewPrivileges=yes && reload=1
done
[[ -z $reload ]] || systemctl daemon-reload

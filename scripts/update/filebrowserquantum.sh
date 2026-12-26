#!/bin/bash
# FileBrowser Quantum's unit written before it had a /tmp of its own and hid the user's keys: drop-ins add both, applied at
# its next start (no restart here, it would cut an upload). Never over a PrivateTmp= the admin set; an InaccessiblePaths= of
# theirs is a list, which this one adds to

[[ -f /install/.filebrowserquantum.lock ]] || exit 0
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

reload=
unit_dropin filebrowserquantum tmp PrivateTmp PrivateTmp=yes && reload=1
unit_dropin filebrowserquantum keys 'InaccessiblePaths=.*/\.ssh' "$(unit_hide_keys "$(_get_master_username)")" && reload=1
[[ -z $reload ]] || systemctl daemon-reload

#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

username=$(_get_master_username)
remove_units=("jackett@${username}")
remove_app jackett Jackett "indexers and settings" "/home/${username}/.config/Jackett" "$username"
rm_as_user "$username" "/home/${username}/Jackett"

#!/bin/bash
# Komga remover. Java 25 stays: other apps may use it.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_app komga Komga "database and settings" "/home/${user}/.config/komga" "$user" /opt/komga

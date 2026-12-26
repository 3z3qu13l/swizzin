#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

rm_if_exists /etc/systemd/system/jfago.service.d
remove_unit jfago

# its settings, Jellyfin login and invites stay, with the account that owns them, unless the master asks;
# JFAGO_PURGE=yes answers without a question
if ask_purge jfago "Delete jfa-go's settings, Jellyfin login and invites in /opt/jfago?"; then
    rm_owned_dir /opt/jfago
    userdel -rf jfago > /dev/null 2>&1
else
    echo_info "jfa-go's data stays in /opt/jfago: a new install uses it again"
fi

# those still there: run again after a failure, apt no longer knows jfa-go, whose repository is gone
packages=()
for package in jfa-go crudini; do
    check_installed "$package" && packages+=("$package")
done
((${#packages[@]})) && apt_remove "${packages[@]}"

rm_if_exists /usr/share/keyrings/jfa-go-archive-keyring.gpg
rm_if_exists /etc/apt/sources.list.d/jfa-go.list
rm_if_exists /etc/apt/preferences.d/swizzin-jfago

if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/jfago.conf
    systemctl reload nginx
fi

rm_if_exists /install/.jfago.lock

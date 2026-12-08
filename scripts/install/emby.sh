#!/bin/bash
#
# [Swizzin :: Install Emby package]
#
# Author: liara
#
# swizzin Copyright (C) 2019 swizzin.ltd
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

active=()
for rival in jellyfin; do
    if [[ $(systemctl is-active "$rival") == "active" ]]; then
        active+=("$rival")
    fi
done

if [[ ${#active[@]} -gt 0 ]]; then
    case ${EMBY_DISABLE_OTHER,,} in
        yes | no) EMBY_DISABLE_OTHER=${EMBY_DISABLE_OTHER,,} ;;
        "")
            echo_info "Jellyfin and Emby cannot be active at the same time.\nDo you want to disable ${active[*]} and continue with the installation?\nDon't worry, your install will remain"
            if ask "Do you want to disable ${active[*]}?" Y; then
                EMBY_DISABLE_OTHER=yes
            fi
            ;;
        *) echo_warn "EMBY_DISABLE_OTHER must be yes or no; \"$EMBY_DISABLE_OTHER\" is read as no" ;;
    esac
    if [[ $EMBY_DISABLE_OTHER == "yes" ]]; then
        echo_progress_start "Disabling service"
        systemctl disable -q --now "${active[@]}" >> "${log}" 2>&1
        echo_progress_done
    else
        echo_error "${active[*]} running; set EMBY_DISABLE_OTHER=yes to disable it and install Emby"
        exit 1
    fi
fi

echo_progress_start "Downloading emby installer"
current=$(github_latest_version MediaBrowser/Emby.Releases)
wget -O /tmp/emby.dpkg https://github.com/MediaBrowser/Emby.Releases/releases/download/${current}/emby-server-deb_${current}_$(_os_arch).deb >> $log 2>&1 || {
    echo_error "Failed to download"
    exit 1
}
echo_progress_done "Installer downloaded"

echo_progress_start "Installing emby package"
dpkg -i /tmp/emby.dpkg >> $log 2>&1 || {
    echo_error "Failed to install package"
    exit 1
}
rm /tmp/emby.dpkg
echo_progress_done "Emby package installed"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Setting up Emby nginx configuration"
    bash /usr/local/bin/swizzin/nginx/emby.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "Emby will run on port 8096"
fi

echo_progress_start "Starting Emby"
systemctl restart emby-server > /dev/null 2>&1
echo_progress_done
#shellcheck source=sources/functions/emby
. /etc/swizzin/sources/functions/emby
emby_finish_wizard
touch /install/.emby.lock
echo_success "Emby installed"
echo_info "Emby reads none of your folders yet. For each library folder, run: box media-access emby <folder>"

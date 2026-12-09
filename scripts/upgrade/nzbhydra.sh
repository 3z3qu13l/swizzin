#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [[ ! -f /install/.nzbhydra.lock ]]; then
    echo_error "NZBHydra doesn't appear to be installed!"
    exit 1
fi
active=$(systemctl is-active nzbhydra)
username=$(_get_master_username)

apt_install default-jre-headless unzip

localversion=$(cat /opt/nzbhydra2/.swizzin_version 2> /dev/null)
latest=$(github_release_asset theotherp/nzbhydra2 "linux.*$(_os_arch)|$(_os_arch).*linux")
if [[ -z $latest ]]; then
    echo_error "Failed to query GitHub for the latest NZBHydra release"
    exit 1
fi
latestversion=$(echo $latest | grep -oP 'v\d+\.\d+\.\d+')
if [[ -z $latestversion ]]; then
    echo_error "Could not read the latest NZBHydra version from ${latest}"
    exit 1
fi
if [[ -z $localversion ]] || dpkg --compare-versions ${localversion#v} lt ${latestversion#v}; then
    echo_progress_start "Upgrading NZBHydra to ${latestversion}"
    # downloaded first, so a failed download leaves the current install in place
    archive=$(mktemp) || exit 1
    wget -O "$archive" ${latest} >> ${log} 2>&1 || {
        echo_error "Failed to download NZBHydra ${latestversion}"
        rm -f "$archive"
        exit 1
    }
    unzip -tq "$archive" >> ${log} 2>&1 || {
        echo_error "The downloaded NZBHydra archive is corrupt"
        rm -f "$archive"
        exit 1
    }
    cd /opt
    rm_if_exists /opt/nzbhydra2
    mkdir nzbhydra2
    cd nzbhydra2
    unzip "$archive" >> ${log} 2>&1 || {
        echo_error "Failed to extract NZBHydra, reinstall it with: box remove nzbhydra && box install nzbhydra"
        rm -f "$archive"
        exit 1
    }
    rm -f "$archive"

    chmod +x core nzbhydra2wrapperPy3.py
    echo "$latestversion" > /opt/nzbhydra2/.swizzin_version
    chown -R ${username}: /opt/nzbhydra2

    if [[ $active == "active" ]]; then
        systemctl restart nzbhydra
    fi
    echo_progress_done "Installed"
else
    echo_info "Installed version (${localversion}) matches latest version (${latestversion})."
    exit 0
fi

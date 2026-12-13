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
    tmp_cleanup_add "$archive"
    wget --timeout=30 --tries=3 -O "$archive" ${latest} >> ${log} 2>&1 || {
        echo_error "Failed to download NZBHydra ${latestversion}"
        exit 1
    }
    unzip -tq "$archive" >> ${log} 2>&1 || {
        echo_error "The downloaded NZBHydra archive is corrupt"
        exit 1
    }
    # extracted next to the current install, which keeps running until the swap
    rm -rf /opt/nzbhydra2.new
    mkdir /opt/nzbhydra2.new
    unzip "$archive" -d /opt/nzbhydra2.new >> ${log} 2>&1 || {
        rm -rf /opt/nzbhydra2.new
        echo_error "Failed to extract NZBHydra ${latestversion}, the current version is left in place"
        exit 1
    }

    chmod +x /opt/nzbhydra2.new/core /opt/nzbhydra2.new/nzbhydra2wrapperPy3.py
    echo "$latestversion" > /opt/nzbhydra2.new/.swizzin_version
    chown -R ${username}: /opt/nzbhydra2.new

    [[ $active == "active" ]] && systemctl stop nzbhydra
    rm -rf /opt/nzbhydra2.old
    if [[ -d /opt/nzbhydra2 ]] && ! mv /opt/nzbhydra2 /opt/nzbhydra2.old; then
        rm -rf /opt/nzbhydra2.new
        [[ $active == "active" ]] && systemctl start nzbhydra
        echo_error "Could not move the current NZBHydra aside"
        exit 1
    fi
    if ! mv /opt/nzbhydra2.new /opt/nzbhydra2; then
        [[ -d /opt/nzbhydra2.old ]] && mv /opt/nzbhydra2.old /opt/nzbhydra2 && [[ $active == "active" ]] && systemctl start nzbhydra
        echo_error "Could not install NZBHydra in /opt/nzbhydra2"
        exit 1
    fi
    rm -rf /opt/nzbhydra2.old
    [[ $active == "active" ]] && systemctl start nzbhydra
    echo_progress_done "Installed"
    echo_success "NZBHydra upgraded to ${latestversion}"
else
    echo_info "Installed version (${localversion}) matches latest version (${latestversion})."
    exit 0
fi

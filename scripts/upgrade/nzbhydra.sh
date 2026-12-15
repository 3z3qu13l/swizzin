#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra

if [[ ! -f /install/.nzbhydra.lock ]]; then
    echo_error "NZBHydra doesn't appear to be installed!"
    exit 1
fi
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
# nzbhydra2.old: kept by an upgrade that did not start, installed again
if [[ -z $localversion || -d /opt/nzbhydra2.old ]] || dpkg --compare-versions ${localversion#v} lt ${latestversion#v}; then
    echo_progress_start "Upgrading NZBHydra to ${latestversion}"
    # downloaded first, so a failed download leaves the current install in place
    archive=$(mktemp) || exit 1
    tmp_cleanup_add "$archive"
    wget --timeout=30 --tries=3 -O "$archive" ${latest} >> ${log} 2>&1 || {
        echo_error "Failed to download NZBHydra ${latestversion}"
        exit 1
    }
    release_digest_ok "$archive" "$latest" || {
        echo_error "The NZBHydra ${latestversion} download did not pass its sha256 check, see ${log}"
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

    echo_progress_done "Downloaded"

    # the new version migrates its database on its first start
    release_swap NZBHydra nzbhydra /opt/nzbhydra2 "$latestversion" "$localversion" _nzbhydra_answers "$username" \
        "/home/${username}/.config/nzbhydra2" database/nzbhydra.mv.db nzbhydra.yml
    echo_success "NZBHydra upgraded to ${latestversion}"
else
    echo_info "Installed version (${localversion}) matches latest version (${latestversion})."
    exit 0
fi

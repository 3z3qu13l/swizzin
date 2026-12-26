#!/bin/bash
# Simple tool to grab the latest release of emby

if [[ ! -f /install/.emby.lock ]]; then
    echo_error "Emby doesn't appear to be installed!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
latest=$(github_latest_version MediaBrowser/Emby.Releases)
current=$(dpkg-query -f='${Version}' --show emby-server 2>> "$log")
if [[ -z $current ]]; then
    echo_error "The emby-server package is not installed: box remove emby, then box install emby"
    exit 1
fi
if [[ -z $latest ]]; then
    echo_error "Failed to query GitHub for the latest Emby release"
    exit 1
fi

if dpkg --compare-versions "${latest}" gt "${current}"; then
    echo_info "Upgrading Emby"
    releases=https://github.com/MediaBrowser/Emby.Releases/releases/download
    # The installed release is fetched first, so a failed upgrade can always be rolled back to it
    emby_tmp=$(mktemp -d) || exit 1
    tmp_cleanup_add "$emby_tmp"
    previous_url="${releases}/${current}/emby-server-deb_${current}_$(_os_arch).deb"
    latest_url="${releases}/${latest}/emby-server-deb_${latest}_$(_os_arch).deb"
    if ! wget --timeout=30 --tries=3 -O "$emby_tmp/emby-previous.dpkg" "$previous_url" >> "$log" 2>&1 ||
        ! release_digest_ok "$emby_tmp/emby-previous.dpkg" "$previous_url"; then
        echo_error "Could not download and check (sha256) the installed Emby ${current} to roll back to, not upgrading (see ${log}). To upgrade without a rollback, install the latest .deb by hand with dpkg -i"
        exit 1
    fi
    wget --timeout=30 --tries=3 -O "$emby_tmp/emby.dpkg" "$latest_url" >> "$log" 2>&1 || {
        echo_error "Emby failed to download"
        exit 1
    }
    release_digest_ok "$emby_tmp/emby.dpkg" "$latest_url" || {
        echo_error "The Emby ${latest} download did not pass its sha256 check, see ${log}"
        exit 1
    }
    was_active=$(systemctl is-active emby-server)
    if ! dpkg -i --force-confdef --force-confold "$emby_tmp/emby.dpkg" >> "${log}" 2>&1; then
        if [[ $(dpkg-query -f='${db:Status-Status} ${Version}' -W emby-server) == "installed ${current}" ]]; then
            # dpkg changed nothing (busy lock, preinst failure it already undid)
            echo_error "Emby ${latest} failed to install, ${current} is unchanged, see ${log}"
        else
            echo_warn "Emby ${latest} failed to install, rolling back to ${current}"
            if ! dpkg -i --force-confdef --force-confold "$emby_tmp/emby-previous.dpkg" >> "${log}" 2>&1; then
                echo_error "Emby could not be upgraded nor restored to ${current}, see ${log}"
            elif [[ $was_active == active ]] && ! { sleep 15 && systemctl is-active -q emby-server; }; then
                # the new version may already have migrated Emby's database, which the old one cannot read
                echo_error "Emby ${current} was restored but does not start, see journalctl -u emby-server"
            else
                echo_error "Emby could not be upgraded, ${current} was restored"
            fi
        fi
        exit 1
    fi
    # its first start on a new version can migrate its database, which the previous one could not read any more
    port=$(xml_value HttpServerPortNumber 2> /dev/null < /var/lib/emby/config/system.xml)
    _valid_port "$port" || port=8096
    if [[ $was_active == active ]] && ! wait_http "http://127.0.0.1:${port}/emby/System/Info/Public" 300 -f; then
        echo_error "Emby was upgraded to ${latest} but does not answer (journalctl -u emby-server)"
        exit 1
    fi
    echo_success "Emby upgraded to ${latest}"
else
    echo_info "Emby is already up to date!"
fi

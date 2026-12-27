#!/bin/bash
# Simple tool to grab the latest release of emby

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/emby
. /etc/swizzin/sources/functions/emby

# no-rollback: the previous package goes back when the new one does not install; once the new release has started, it may
# have migrated the library, which the previous one cannot read

current=$(dpkg-query -f='${Version}' --show emby-server 2>> "$log")
if [[ -z $current ]]; then
    echo_error "The emby-server package is not installed: box remove emby, then box install emby"
    exit 1
fi
latest=$(github_latest_or_exit Emby MediaBrowser/Emby.Releases) || exit 1
if ! dpkg --compare-versions "${latest}" gt "${current}"; then
    echo_info "Emby is already up to date!"
    exit 0
fi

echo_info "Upgrading Emby"
emby_mktemp
release_fetch "Emby ${latest}" "$(emby_deb_url "$latest")" "$emby_tmp/emby.deb" digest
was_active=$(systemctl is-active emby-server)
if ! dpkg -i --force-confdef --force-confold "$emby_tmp/emby.deb" >> "${log}" 2>&1; then
    if [[ $(dpkg-query -f='${db:Status-Status} ${Version}' -W emby-server) == "installed ${current}" ]]; then
        # dpkg changed nothing (busy lock, preinst failure it already undid)
        echo_error "Emby ${latest} failed to install, ${current} is unchanged, see ${log}"
        exit 1
    fi
    echo_warn "Emby ${latest} failed to install, rolling back to ${current}"
    previous_url=$(emby_deb_url "$current")
    (release_fetch "Emby ${current}" "$previous_url" "$emby_tmp/emby-previous.deb" source) || {
        echo_error "Emby could not be upgraded nor restored to ${current}: install ${previous_url} with dpkg -i"
        exit 1
    }
    # GitHub has a sha256 for the releases since June 2025 only. It comes from where the installed one came from
    release_digest_ok "$emby_tmp/emby-previous.deb" "$previous_url"
    case $? in
        0) ;;
        2) echo_warn "Emby ${current} goes back without that check, as it does not work now" ;;
        *)
            echo_error "Emby could not be upgraded nor restored to ${current}: its download is not the release's"
            exit 1
            ;;
    esac
    if ! dpkg -i --force-confdef --force-confold "$emby_tmp/emby-previous.deb" >> "${log}" 2>&1; then
        echo_error "Emby could not be upgraded nor restored to ${current}, see ${log}"
    elif [[ $was_active == active ]] && ! { sleep 15 && systemctl is-active -q emby-server; }; then
        # the new version may already have migrated Emby's database, which the old one cannot read
        echo_error "Emby ${current} was restored but does not start, see journalctl -u emby-server"
    else
        echo_error "Emby could not be upgraded, ${current} was restored"
    fi
    exit 1
fi
# its first start on a new version can migrate its database, which the previous one could not read any more
port=$(_read_owned "$emby_xml" | xml_value HttpServerPortNumber 2> /dev/null)
_valid_port "$port" || port=8096
if [[ $was_active == active ]] && ! wait_http "http://127.0.0.1:${port}/emby/System/Info/Public" 300 -f; then
    echo_error "Emby was upgraded to ${latest} but does not answer (journalctl -u emby-server)"
    exit 1
fi
echo_success "Emby upgraded to ${latest}"

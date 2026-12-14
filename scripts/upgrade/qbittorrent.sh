#!/bin/bash
# qBittorrent Installer for swizzin
# Author: liara

if [[ ! -f /install/.qbittorrent.lock ]]; then
    echo_error "qBittorrent doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

# Source the required functions
#shellcheck source=sources/functions/qbittorrent
. /etc/swizzin/sources/functions/qbittorrent
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/fpm
. /etc/swizzin/sources/functions/fpm

mapfile -t users < <(_get_user_list)

whiptail_qbittorrent

case ${QBITTORRENT_VERSION} in
    [Rr][Ee][Pp][Oo])
        apt_remove --purge qbittorrent-nox
        check_shared_libtorrent_rasterbar qbittorrent
        apt_install qbittorrent-nox
        ;;
    *)
        # first call resolves 'latest' and refuses unsupported versions before anything is removed;
        # the second recomputes the build variables, which the deluge rebuild path may overwrite
        qbittorrent_version_info
        detect_libtorrent_rasterbar_conflict qbittorrent
        qbittorrent_version_info
        install_fpm
        check_swap_on

        if ! skip_libtorrent_qbittorrent; then
            echo_progress_start "Building libtorrent-rasterbar"
            build_libtorrent_qbittorrent
            echo_progress_done
        fi
        echo_progress_start "Building qBittorrent"
        build_qbittorrent
        cleanup_repo_libtorrent
        echo_progress_done
        check_swap_off
        ;;
esac
installed=$(qbittorrent-nox --version 2> /dev/null | grep -oP '\d+\.\d+\.\d+')
for user in "${users[@]}"; do
    if [[ -n $installed ]] && dpkg --compare-versions "$installed" lt 5.3; then
        qbittorrent_webui_before_53 "$user"
    else
        systemctl try-restart qbittorrent@${user}
    fi
done
echo_success "qBittorrent upgraded"

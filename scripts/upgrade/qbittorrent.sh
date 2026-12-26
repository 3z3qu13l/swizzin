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
        # in place, over a build swizzin made too (a newer version): removed first, a failed install would leave no
        # qBittorrent for the users' next restart
        # shellcheck disable=SC2119 # its arguments are optional, none needed here
        apt_update
        # the version apt picks by its priorities: a build swizzin made is only in dpkg's status, priority 100
        repo_version=$(LC_ALL=C apt-cache policy qbittorrent-nox | awk '/Candidate:/ {print $2}')
        if [[ -z $repo_version || $repo_version == "(none)" ]]; then
            echo_error "The distribution offers no qbittorrent-nox, the installed one stays"
            exit 1
        fi
        # apt_install exits on a failure, before anything was removed
        apt_install --replace "qbittorrent-nox=${repo_version}"
        # a build was held, so that apt never replaced it: the distribution's follows apt upgrade
        apt-mark unhold qbittorrent-nox >> "$log" 2>&1
        check_shared_libtorrent_rasterbar qbittorrent
        ;;
    *)
        qbittorrent_version_info
        libtorrent_record_repo_packages qbittorrent
        install_fpm
        check_swap_on
        build_prepare qBittorrent 2048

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
# restarted below: also those a user started during the build
mapfile -t running < <(units_running "${users[@]/#/qbittorrent@}")
installed=$(qbittorrent-nox --version 2> /dev/null | grep -oP '\d+\.\d+\.\d+')
for user in "${users[@]}"; do
    if [[ -n $installed ]] && dpkg --compare-versions "$installed" lt 5.3; then
        qbittorrent_webui_before_53 "$user"
    fi
done
restart_checked qBittorrent "${running[@]}" || exit 1
echo_success "qBittorrent upgraded"

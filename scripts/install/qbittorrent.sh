#!/bin/bash
# qBittorrent Installer for swizzin
# Author: liara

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

if [[ -n $1 ]]; then
    user=$1
    qbittorrent_user_config "${user}" || exit 1
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/qbittorrent.sh
        systemctl reload nginx
        echo_progress_done
    else
        echo_warn_open "qBittorrent of $user" "http://<your server>:${port}"
    fi
    exit 0
fi

whiptail_qbittorrent

case ${QBITTORRENT_VERSION} in
    [Rr][Ee][Pp][Oo])
        apt_install qbittorrent-nox
        ;;
    *)
        qbittorrent_version_info
        libtorrent_record_repo_packages qbittorrent
        install_fpm
        check_swap_on

        if ! skip_libtorrent_qbittorrent; then
            echo_progress_start "Building libtorrent-rasterbar"
            build_libtorrent_qbittorrent
            echo_progress_done "Build completed"
        fi
        echo_progress_start "Building qBittorrent"
        build_qbittorrent
        cleanup_repo_libtorrent
        echo_progress_done
        check_swap_off
        ;;
esac

qbittorrent_service
for user in "${users[@]}"; do
    echo_progress_start "Enabling qbittorrent for $user"
    qbittorrent_user_config "${user}" || continue
    systemctl enable -q --now "qbittorrent@${user}" 2>&1 | tee -a "$log"
    echo_progress_done "Started qbt for $user"
    [[ -f /install/.nginx.lock ]] || echo_warn_open "qBittorrent of $user" "http://<your server>:${port}"
done
if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/qbittorrent.sh
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done
fi

# the master's instance
master=$(_get_master_username)
if [[ -f /home/${master}/.config/qBittorrent/qBittorrent.conf ]] &&
    ! wait_http "http://127.0.0.1:$(qbittorrent_webui_setting "$master" Port)/" 300; then
    echo_error "qBittorrent did not start (journalctl -u qbittorrent@${master})"
    exit 1
fi
touch /install/.qbittorrent.lock
echo_success "qBittorrent installed"

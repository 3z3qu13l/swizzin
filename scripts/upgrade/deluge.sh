#!/bin/bash
# Deluge upgrade/downgrade/reinstall script
# Author: liara
if [[ ! -f /install/.deluge.lock ]]; then
    echo_error "Deluge doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

#shellcheck source=sources/functions/deluge
. /etc/swizzin/sources/functions/deluge
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/fpm
. /etc/swizzin/sources/functions/fpm

whiptail_deluge
mapfile -t users < <(_get_user_list)

case ${DELUGE_VERSION} in
    [Rr][Ee][Pp][Oo])
        apt_install_deluge
        ;;
    *)
        libtorrent_record_repo_packages deluge
        deluge_version_info

        install_fpm
        if ! skip_libtorrent_deluge; then
            check_swap_on
            build_prepare Deluge 2048
            echo_progress_start "Rebuilding libtorrent"
            build_libtorrent_deluge
            check_swap_off
            echo_progress_done
        fi
        echo_progress_start "Upgrading Deluge. Please wait"
        build_deluge
        cleanup_repo_libtorrent
        echo_progress_done
        ;;
esac

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Reconfiguring deluge nginx configs"
    bash /etc/swizzin/scripts/nginx/deluge.sh
    systemctl reload nginx
    echo_progress_done
fi

# restarted below: also those a user started during the build
mapfile -t running < <(units_running "${users[@]/#/deluged@}" "${users[@]/#/deluge-web@}")

echo_progress_start "Fixing Web Service and Hostlist"
dweb_check
echo_progress_done

for u in "${users[@]}"; do
    echo_progress_start "Running ltconfig check ..."
    ltconfig
    echo_progress_done
done
restart_checked Deluge "${running[@]}" || exit 1
echo_success "Deluge upgraded"

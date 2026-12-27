#!/bin/bash
# Deluge upgrade/downgrade/reinstall script
# Author: liara
# no-rollback: the installed Deluge is replaced only once the new one is built, put back when its package fails, an instance that does not stay up is named, and DELUGE_VERSION=repo or 2.2.x box upgrade deluge changes to the other one

#shellcheck source=sources/functions/deluge
. /etc/swizzin/sources/functions/deluge
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/fpm
. /etc/swizzin/sources/functions/fpm

whiptail_deluge
mapfile -t users < <(_get_user_list)

case ${DELUGE_VERSION} in
    [Rr][Ee][Pp][Oo])
        apt_install_deluge
        ;;
    *)
        deluge_build
        ;;
esac

# the installs made before it, and a port changed since
deluge_jail_write
# in a subshell: a conf nginx refuses does not end the upgrade
(nginx_app_setup deluge Deluge)

# restarted below: also those a user started during the build
mapfile -t running < <(units_running "${users[@]/#/deluged@}" "${users[@]/#/deluge-web@}")

# a lost SSH session or a Ctrl-C would leave the web interfaces, stopped now, that way
trap '' INT HUP TERM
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

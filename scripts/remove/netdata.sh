#! /bin/bash
# Netdata uninstaller for swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata

if [[ -f /usr/libexec/netdata/netdata-uninstaller.sh ]]; then
    /usr/libexec/netdata/netdata-uninstaller.sh --yes --env /etc/netdata/.environment -f >> "$log" 2>&1 || {
        echo_error "Netdata remover failed!"
        exit 1
    }
else
    bash <(curl -Ssf --connect-timeout 10 --max-time 60 https://get.netdata.cloud/kickstart.sh 2>> "${log}" || { echo "exit 1"; }) --uninstall --non-interactive --disable-telemetry >> "$log" 2>&1 || {
        echo_error "Netdata remover failed!"
        exit 1
    }
fi
# The uninstaller only apt-removes the packages: they stay in dpkg with their repository source, and their
# netdata.service and netdata-updater.timer masked, which a reinstall does not undo for the timer. Purging clears all that.
mapfile -t leftovers < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'netdata*' 2> /dev/null | awk '$1 == "rc" {print $2}')
if ((${#leftovers[@]})); then
    dpkg --purge "${leftovers[@]}" >> "$log" 2>&1 || echo_warn "Could not purge ${leftovers[*]}"
fi
# a system account only: never a person who happens to be called netdata
if uid=$(id -u netdata 2> /dev/null) && ((uid < 1000)); then userdel -f netdata >> "$log" 2>&1; fi
if getent group netdata > /dev/null; then groupdel netdata >> "$log" 2>&1; fi
rm -f /etc/nginx/apps/netdata.conf "$netdata_tmpfiles"
rm -rf "${netdata_socket%/*}"
nginx_reload
rm -rf /install/.netdata.lock

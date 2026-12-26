#! /bin/bash
# Netdata uninstaller for swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata

systemctl disable -q --now netdata 2> /dev/null
# every netdata package, its plugins, and the netdata-repo package an install by Netdata's own script added with its
# apt source; purged, not removed, so that none stays in dpkg with its units masked
# held or half-installed ones included
mapfile -t packages < <(dpkg-query -W -f='${db:Status-Status} ${Package}\n' 'netdata*' 2> /dev/null | awk '$1 != "not-installed" {print $2}')
if ((${#packages[@]})); then
    apt_remove --purge "${packages[@]}"
fi
# the purge leaves the folder the install created and the logs netdata wrote
rm -rf /etc/netdata /var/log/netdata
# without them apt keeps querying Netdata's repository on every update
apt_repo_remove netdata "$netdata_keyring" "$netdata_list"
# a system account only: never a person who happens to be called netdata
if uid=$(id -u netdata 2> /dev/null) && ((uid < 1000)); then userdel -f netdata >> "$log" 2>&1; fi
if getent group netdata > /dev/null; then groupdel netdata >> "$log" 2>&1; fi
rm -f "$netdata_tmpfiles"
rm -rf "${netdata_socket%/*}"
nginx_app_remove netdata
rm -rf /install/.netdata.lock

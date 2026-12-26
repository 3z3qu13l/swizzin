#!/bin/bash
# Upgrades Syncthing from its apt repository

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# no-rollback: apt replaces the old release, and once started, a new major version may have converted the index, which the
# old one cannot read. An instance that does not stay up is named (restart_checked)

before=$(dpkg-query -f='${Version}' --show syncthing 2> /dev/null)
apt_update
apt_install --only-upgrade syncthing
after=$(dpkg-query -f='${Version}' --show syncthing 2> /dev/null)
if [[ $before == "$after" ]]; then
    echo_info "Syncthing ${after} is the latest version"
    exit 0
fi
mapfile -t running < <(systemctl list-units 'syncthing@*' --state=active --plain --no-legend | awk '{print $1}')
restart_checked Syncthing "${running[@]}" || exit 1
echo_success "Syncthing upgraded from ${before} to ${after}"

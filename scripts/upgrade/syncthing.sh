#!/bin/bash
if [[ ! -f /install/.syncthing.lock ]]; then
    echo_error "Syncthing not installed"
    exit 1
fi
before=$(dpkg-query -f='${Version}' --show syncthing 2> /dev/null)
apt_update
apt_install --only-upgrade syncthing
after=$(dpkg-query -f='${Version}' --show syncthing 2> /dev/null)
if [[ $before == "$after" ]]; then
    echo_info "Syncthing ${after} is the latest version"
    exit 0
fi
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl try-restart 'syncthing@*' >> "$log" 2>&1
echo_success "Syncthing upgraded from ${before} to ${after}"

#!/bin/bash

#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra

username=$(_get_master_username)

apt_install default-jre-headless unzip

localversion=$(release_installed_version /opt/nzbhydra2)
nzbhydra_latest
# nzbhydra2.old: kept by an upgrade that did not start, installed again
if [[ -n $localversion && ! -d /opt/nzbhydra2.old ]] && dpkg --compare-versions "${localversion#v}" ge "${nzbhydra_version#v}"; then
    echo_info "Installed version (${localversion}) matches latest version (${nzbhydra_version})."
    exit 0
fi
# extracted next to the current install, which keeps running until the swap
nzbhydra_fetch "$username"
# the new version migrates its database on its first start
release_swap NZBHydra nzbhydra /opt/nzbhydra2 "$nzbhydra_version" "$localversion" _nzbhydra_answers "$username" \
    "/home/${username}/.config/nzbhydra2" database/nzbhydra.mv.db nzbhydra.yml
echo_success "NZBHydra upgraded to ${nzbhydra_version}"

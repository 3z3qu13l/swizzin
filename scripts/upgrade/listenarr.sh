#!/bin/bash
# Listenarr upgrader: the release pinned in sources/functions/listenarr, its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

if [[ ! -f /install/.listenarr.lock ]]; then
    echo_error "Listenarr doesn't appear to be installed!"
    exit 1
fi

# a listenarr.old kept by an upgrade that did not start: installed again
if [[ $(listenarr_installed_version) == "$listenarr_version" && ! -d ${listenarr_dir}.old ]]; then
    echo_info "Listenarr is already at ${listenarr_version}, the version swizzin pins: box update brings newer pins"
    exit 0
fi

listenarr_download
echo_success "Listenarr upgraded to ${listenarr_version}"

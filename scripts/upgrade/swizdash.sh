#!/bin/bash
# swizdash upgrade, installs the release pinned in sources/functions/swizdash

if [[ ! -f /install/.swizdash.lock ]]; then
    echo_error "swizdash is not installed"
    exit 1
fi

#shellcheck source=sources/functions/swizdash
. /etc/swizzin/sources/functions/swizdash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# The nginx config follows the installed swizdash: which accounts log in depends on its version
function _swizdash_nginx() {
    bash /etc/swizzin/scripts/nginx/swizdash.sh && systemctl reload nginx
}

if [[ -z $SWIZDASH_ARCHIVE && $(jq -r .version "${swizdash_dir}/package.json" 2> /dev/null) == "$swizdash_version" ]]; then
    # written again all the same: an earlier upgrade may have stopped before it
    _swizdash_nginx || echo_warn "Could not write swizdash's nginx config: run box upgrade swizdash again once nginx -t passes"
    echo_info "swizdash is already at ${swizdash_version}, the version swizzin pins: box update brings newer pins"
    exit 0
fi

swizdash_download
swizdash_token
swizdash_ptrace
# nginx only once the new release answered: a release put back keeps the config written for it. An older swizdash,
# installed back later, must never answer behind a config that lets every user in: stopped when it cannot be written
if ! _swizdash_nginx; then
    systemctl stop swizdash.socket swizdash
    echo_error "swizdash's nginx config could not be written: swizdash stays stopped. Run box upgrade swizdash again once nginx -t passes"
    exit 1
fi
swizdash_systemd
echo_success "swizdash upgraded"

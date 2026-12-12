#!/bin/bash
# swizdash upgrade, installs the release pinned in sources/functions/swizdash

if [[ ! -f /install/.swizdash.lock ]]; then
    echo_error "swizdash is not installed"
    exit 1
fi

#shellcheck source=sources/functions/swizdash
. /etc/swizzin/sources/functions/swizdash

# The nginx config follows the installed swizdash: which accounts log in depends on its version
function _swizdash_nginx() {
    bash /usr/local/bin/swizzin/nginx/swizdash.sh && systemctl reload nginx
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
# nginx first, while swizdash is stopped: an older swizdash, installed back, must never answer behind a config that lets every user in
if ! _swizdash_nginx; then
    echo_error "swizdash's nginx config could not be written: swizdash stays stopped. Run box upgrade swizdash again once nginx -t passes"
    exit 1
fi
swizdash_systemd
echo_success "swizdash upgraded"

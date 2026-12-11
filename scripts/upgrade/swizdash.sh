#!/bin/bash
# swizdash upgrade, installs the release pinned in sources/functions/swizdash

if [[ ! -f /install/.swizdash.lock ]]; then
    echo_error "swizdash is not installed"
    exit 1
fi

#shellcheck source=sources/functions/swizdash
. /etc/swizzin/sources/functions/swizdash

if [[ -z $SWIZDASH_ARCHIVE && $(jq -r .version "${swizdash_dir}/package.json" 2> /dev/null) == "$swizdash_version" ]]; then
    echo_info "swizdash is already at ${swizdash_version}, the version swizzin pins: box update brings newer pins"
    exit 0
fi

# ss checks who listens on a port before the helper sends a password there (0.1.21)
command -v ss > /dev/null || apt_install iproute2
swizdash_download
swizdash_token
swizdash_ptrace
swizdash_systemd
if ! bash /usr/local/bin/swizzin/nginx/swizdash.sh; then
    echo_error "swizdash is upgraded but its nginx config could not be written"
    exit 1
fi
systemctl reload nginx
echo_success "swizdash upgraded"

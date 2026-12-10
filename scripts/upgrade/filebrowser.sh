#!/bin/bash

if [[ ! -f /install/.filebrowser.lock ]]; then
    echo_error "Filebrowser does not appear to be installed!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
username=$(_get_master_username)

case "$(_os_arch)" in
    "amd64" | "arm64")
        fb_arch="$(_os_arch)"
        ;;
    *)
        echo_error "$(_os_arch) not supported by filebrowser"
        exit 1
        ;;
esac

dlurl=$(github_release_asset filebrowser/filebrowser "linux-${fb_arch}.*\.tar\.gz$") || {
    echo_error "Could not find the latest File Browser release for ${fb_arch}"
    exit 1
}

# the master owns ~/bin: everything there is done as them, so a link they planted only reaches their own files
fb_dir=$(mktemp -d) || exit 1
_as_user "$username" mv /home/${username}/bin/filebrowser /home/${username}/bin/filebrowser.bak
wget -O "$fb_dir/filebrowser.tar.gz" "$dlurl" >> $log 2>&1 || {
    _as_user "$username" mv "/home/${username}/bin/filebrowser.bak" "/home/${username}/bin/filebrowser"
    rm -rf "$fb_dir"
    echo_error "Failed to download archive"
    exit 1
}
_as_user "$username" tar -xvzf - --exclude LICENSE --exclude README.md -C "/home/${username}/bin" < "$fb_dir/filebrowser.tar.gz" >> $log 2>&1 || {
    _as_user "$username" mv "/home/${username}/bin/filebrowser.bak" "/home/${username}/bin/filebrowser"
    rm -rf "$fb_dir"
    echo_error "Failed to extract downloaded file"
    exit 1
}

rm -rf "$fb_dir"
_as_user "$username" chmod 700 "/home/${username}/bin/filebrowser"
if [[ ! -f /home/${username}/bin/filebrowser ]]; then
    echo_error "Something went wrong during the upgrade, reverting changes"
    _as_user "$username" mv /home/${username}/bin/filebrowser.bak /home/${username}/bin/filebrowser
    exit 1
fi
_as_user "$username" rm /home/${username}/bin/filebrowser.bak
systemctl try-restart filebrowser
echo_success "File Browser upgraded"

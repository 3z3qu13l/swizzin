#!/bin/bash
user=$(cut -d: -f1 < /root/.master.info)

if [[ ! -f /install/.sabnzbd.lock ]]; then
    echo_error "SABnzbd not detected. Exiting!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
localversion=$(python3_venv_run sabnzbd python /opt/sabnzbd/SABnzbd.py --version | grep -m1 SABnzbd | cut -d- -f2)
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-setuptools python3-pip python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev

if dpkg --compare-versions ${localversion:-0.0} lt ${latestversion}; then
    echo_progress_start "Downloading latest source"
    # not a fixed name in /tmp, where any user could put their own archive first
    sab_dir=$(mktemp -d) || exit 1
    # stops before the current install is deleted
    wget -q --timeout=30 --tries=3 -O "$sab_dir/sabnzbd.tar.gz" "$latest" || {
        echo_error "Failed to download SABnzbd ${latestversion}"
        rm -rf "$sab_dir"
        exit 1
    }
    # extracted next to the current install, which is swapped only once the archive is complete
    new=$(mktemp -d /opt/sabnzbd.XXXXXX) || exit 1
    if ! tar xzf "$sab_dir/sabnzbd.tar.gz" --strip-components=1 -C "$new" >> "$log" 2>&1; then
        echo_error "Failed to extract SABnzbd ${latestversion}, the current version stays"
        rm -rf "$sab_dir" "$new"
        exit 1
    fi
    rm -rf "$sab_dir"
    chmod 755 "$new"
    chown -R ${user}: "$new"
    rm -rf /opt/sabnzbd
    mv "$new" /opt/sabnzbd
    echo_progress_done

    echo_progress_start "Checking pip requirements"
    python3_venv_run sabnzbd pip install -r /opt/sabnzbd/requirements.txt >> "$log" 2>&1 || echo_warn "SABnzbd's python dependencies failed to install, see $log"
    echo_progress_done
    systemctl try-restart sabnzbd
    echo_success "SABnzbd upgraded to ${latestversion}"
else
    echo_info "Nothing to do! Current version (${localversion}) matches the remote version (${latestversion})"
    exit 0
fi

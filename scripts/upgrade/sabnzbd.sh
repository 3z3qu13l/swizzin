#!/bin/bash
user=$(cut -d: -f1 < /root/.master.info)

if [[ ! -f /install/.sabnzbd.lock ]]; then
    echo_error "SABnzbd not detected. Exiting!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
localversion=$(/opt/.venv/sabnzbd/bin/python /opt/sabnzbd/SABnzbd.py --version | grep -m1 SABnzbd | cut -d- -f2)
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-setuptools python3-pip python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev

if dpkg --compare-versions ${localversion:-0.0} lt ${latestversion}; then
    echo_progress_start "Downloading latest source"
    wget -q -O /tmp/sabnzbd.tar.gz "$latest"
    rm -rf /opt/sabnzbd
    mkdir -p /opt/sabnzbd
    tar xzf /tmp/sabnzbd.tar.gz --strip-components=1 -C /opt/sabnzbd >> "$log" 2>&1
    chown -R ${user}: /opt/sabnzbd
    echo_progress_done
    rm /tmp/sabnzbd.tar.gz

    echo_progress_start "Checking pip requirements"
    sudo -u ${user} bash -c "/opt/.venv/sabnzbd/bin/pip install -r /opt/sabnzbd/requirements.txt" >> "$log" 2>&1
    echo_progress_done
    systemctl try-restart sabnzbd
    echo_info "SABnzbd has been upgraded to version ${latestversion}!"
else
    echo_info "Nothing to do! Current version (${localversion}) matches the remote version (${latestversion})"
    exit 0
fi

#!/bin/bash
#
# Install sabnzbd for swizzin
#
# swizzin Copyright (C) 2020 swizzin.ltd
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/pyenv
. /etc/swizzin/sources/functions/pyenv
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
password="$(_get_user_password ${user})"
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-setuptools python3-pip python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev
install_rar
python3_venv ${user} sabnzbd

echo_progress_start "Downloading and extracting sabnzbd"
mkdir -p /opt/sabnzbd
# not a fixed name in /tmp, where any user could put their own archive first
sab_dir=$(mktemp -d) || exit 1
wget -O "$sab_dir/sabnzbd.tar.gz" "$latest" >> "${log}" 2>&1 || {
    echo_error "Failed to download archive"
    rm -rf "$sab_dir"
    exit 1
}
tar xzf "$sab_dir/sabnzbd.tar.gz" --strip-components=1 -C /opt/sabnzbd >> "${log}" 2>&1
rm -rf "$sab_dir"
# before pip, which reads requirements.txt as the master
chown -R ${user}: /opt/sabnzbd
echo_progress_done

echo_progress_start "Installing pip requirements"

python3_venv_run sabnzbd pip install --upgrade pip wheel >> "${log}" 2>&1
python3_venv_run sabnzbd pip install -r /opt/sabnzbd/requirements.txt >> "${log}" 2>&1 || {
    echo_error "SABnzbd's python dependencies failed to install, see ${log}"
    exit 1
}
echo_progress_done

mkdir -p /home/${user}/.config/sabnzbd
mkdir -p /home/${user}/Downloads/{complete,incomplete}

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/sabnzbd.service << SABSD
[Unit]
Description=Sabnzbd
Wants=network-online.target
After=network-online.target

[Service]
User=${user}
ExecStart=/opt/.venv/sabnzbd/bin/python /opt/sabnzbd/SABnzbd.py --config-file /home/${user}/.config/sabnzbd/sabnzbd.ini --logging 1
WorkingDirectory=/opt/sabnzbd
Restart=on-failure

[Install]
WantedBy=multi-user.target
SABSD

echo_progress_start "Configuring SABnzbd"
cat > /home/${user}/.config/sabnzbd/sabnzbd.ini << SAB_INI
[misc]
host_whitelist = $(hostname -f), $(hostname)
host = 0.0.0.0
port = 65080
download_dir = ~/Downloads/incomplete
complete_dir = ~/Downloads/complete
ionice = -c2 -n5
par_option = -t4
nice = -n10
pause_on_post_processing = 1
enable_all_par = 1
direct_unpack_threads = 1
username = "${user}"
url_base = "sabnzbd"
SAB_INI
chown -h ${user}: /home/${user}/.config
chown -R ${user}: /home/${user}/.config/sabnzbd
chown ${user}: /home/${user}/Downloads
chown ${user}: /home/${user}/Downloads/{complete,incomplete}
# configobj picks the quoting that keeps any password intact; written as the user, whose file it is.
# Without it SABnzbd would run with no password, so the install stops. The password comes on stdin, out of the process list
printf '%s' "${password}" | (cd / && runuser -u "${user}" -- /opt/.venv/sabnzbd/bin/python -c 'import sys; from configobj import ConfigObj; c = ConfigObj(sys.argv[1], encoding="utf-8"); c["misc"]["password"] = sys.stdin.buffer.read().decode("utf-8"); c.write()' /home/${user}/.config/sabnzbd/sabnzbd.ini) || {
    echo_error "Could not set the SABnzbd password"
    exit 1
}
echo_progress_done

echo_progress_start "Starting SABnzbd"
systemctl enable -q --now sabnzbd 2>&1 | tee -a "${log}"
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring Nginx"
    bash /usr/local/bin/swizzin/nginx/sabnzbd.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SabNzbd will run on port 65080"
fi

echo_success "Sabnzbd installed"
touch /install/.sabnzbd.lock

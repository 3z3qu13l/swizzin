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

#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
password="$(_get_user_password "${user}")"
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-setuptools python3-pip python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev
install_rar
python3_venv "${user}" sabnzbd

echo_progress_start "Downloading and extracting sabnzbd"
# a folder left by an install that failed is the master's, who could have put links in it
rm_owned_dir /opt/sabnzbd
mkdir /opt/sabnzbd || exit 1
# not a fixed name in /tmp, where any user could put their own archive first
sab_dir=$(mktemp -d) || exit 1
wget --timeout=30 --tries=3 -O "$sab_dir/sabnzbd.tar.gz" "$latest" >> "${log}" 2>&1 || {
    echo_error "Failed to download archive"
    rm -rf "$sab_dir"
    exit 1
}
tar xzf "$sab_dir/sabnzbd.tar.gz" --strip-components=1 -C /opt/sabnzbd >> "${log}" 2>&1 || {
    echo_error "Failed to extract archive"
    rm -rf "$sab_dir"
    exit 1
}
rm -rf "$sab_dir"
# before pip, which reads requirements.txt as the master
chown -R "${user}:" /opt/sabnzbd
echo_progress_done

echo_progress_start "Installing pip requirements"

python3_venv_run sabnzbd pip install --upgrade pip wheel >> "${log}" 2>&1
python3_venv_run sabnzbd pip install -r /opt/sabnzbd/requirements.txt >> "${log}" 2>&1 || {
    echo_error "SABnzbd's python dependencies failed to install, see ${log}"
    exit 1
}
echo_progress_done

_as_user "${user}" mkdir -p /home/"${user}"/.config/sabnzbd /home/"${user}"/Downloads/{complete,incomplete} || {
    echo_error "Could not create SABnzbd's folders for ${user}"
    exit 1
}

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/sabnzbd.service << SABSD
[Unit]
Description=Sabnzbd
Wants=network-online.target
After=network-online.target

[Service]
User=${user}
NoNewPrivileges=yes
$(unit_hide_keys "$user")
ExecStart=/opt/.venv/sabnzbd/bin/python /opt/sabnzbd/SABnzbd.py --config-file /home/${user}/.config/sabnzbd/sabnzbd.ini --logging 1
WorkingDirectory=/opt/sabnzbd
Restart=on-failure

[Install]
WantedBy=multi-user.target
SABSD

echo_progress_start "Configuring SABnzbd"
# behind nginx from its first start: nginx/sabnzbd.sh only moves a SABnzbd installed before nginx
host=0.0.0.0
[[ -f /install/.nginx.lock ]] && host=127.0.0.1
_keep_user_conf "${user}" "/home/${user}/.config/sabnzbd/sabnzbd.ini" host port url_base enable_https << SAB_INI || exit 1
[misc]
host_whitelist = $(hostname -f), $(hostname)
host = ${host}
port = 65080
enable_https = 0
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
# Without it SABnzbd would run with no password, so the install stops
python3_configobj_login sabnzbd "/home/${user}/.config/sabnzbd/sabnzbd.ini" misc username password "${user}" "${password}" || {
    echo_error "Could not set the SABnzbd password"
    exit 1
}
echo_progress_done

echo_progress_start "Starting SABnzbd"
systemctl enable -q --now sabnzbd 2>&1 | tee -a "${log}"
# the port the install wrote in sabnzbd.ini
if ! wait_http http://127.0.0.1:65080/ 300; then
    echo_error "SABnzbd did not start (journalctl -u sabnzbd)"
    exit 1
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring Nginx"
    bash /etc/swizzin/scripts/nginx/sabnzbd.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_warn_open SABnzbd "http://<your server>:65080/sabnzbd/"
fi

echo_success "Sabnzbd installed"
touch /install/.sabnzbd.lock

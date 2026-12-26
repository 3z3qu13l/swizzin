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
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/sabnzbd
. /etc/swizzin/sources/functions/sabnzbd

user=$(_get_master_username)
password="$(_get_user_password "${user}")"
latestversion=$(github_latest_or_exit SABnzbd sabnzbd/sabnzbd) || exit 1

# a folder left by an install that failed is the master's, who could have put links in it
rm_owned_dir /opt/sabnzbd
sabnzbd_fetch "$latestversion" /opt/sabnzbd "$user"
install_rar
python3_venv "${user}" sabnzbd

echo_progress_start "Installing pip requirements"
python3_app_packages sabnzbd || {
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
$(unit_sandbox full)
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
app_must_start SABnzbd sabnzbd wait_http http://127.0.0.1:65080/ 300
echo_progress_done

nginx_app_setup sabnzbd SABnzbd || echo_warn_open SABnzbd "http://<your server>:65080/sabnzbd/"

echo_success "Sabnzbd installed"
touch /install/.sabnzbd.lock

#!/bin/bash
# SickChill installer for swizzin
# Author: liara

#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

user=$(_get_master_username)

sickbeard_no_rival sickchill

LIST=(git python3-dev python3-venv python3-pip)
apt_install "${LIST[@]}"
python3_venv "${user}" sickchill

echo_progress_start "Cloning SickChill"
sickbeard_checkout sickchill SickChill https://github.com/SickChill/SickChill.git "$user"
echo_progress_done

echo_progress_start "Installing SickChill dependencies with pip"
{
    sudo -u "${user}" bash -c "/opt/.venv/sickchill/bin/pip3 install 'setuptools<71'" &&
        sudo -u "${user}" bash -c "/opt/.venv/sickchill/bin/pip3 install 'stevedore<5.2'" &&
        sudo -u "${user}" bash -c "/opt/.venv/sickchill/bin/pip3 install appdirs /opt/sickchill/"
} >> "$log" 2>&1 || {
    echo_error "SickChill's python dependencies failed to install, see $log"
    exit 1
}
echo_progress_done

install_rar

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/sickchill.service << SCSD
[Unit]
Description=SickChill
After=syslog.target network.target

[Service]
Type=forking
GuessMainPID=no
User=${user}
Group=${user}
NoNewPrivileges=yes
$(unit_hide_keys "$user")
ExecStart=/opt/.venv/sickchill/bin/python3 /opt/sickchill/SickChill.py -q --daemon --nolaunch --datadir=/opt/sickchill
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10


[Install]
WantedBy=multi-user.target
SCSD

# its port answers no other machine or local account until the install has set its login and address
firststart_offline sickchill 8081
systemctl enable -q --now sickchill 2>&1 | tee -a "$log"
echo_progress_done "Sickchill started"

echo_progress_start "Setting the SickChill login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
# a kept config.ini may hold a login swizzin cannot rewrite (encrypted): it is kept
if ! sickbeard_set_login sickchill "$user" "$(_get_user_password "$user")"; then
    sickbeard_has_login sickchill || install_no_login sickchill SickChill sickchill
    echo_warn "SickChill keeps the login it already has: it could not be made the master's (see $log)"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/sickchill.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SickChill will run on port 8081"
fi
firststart_online sickchill

echo_success "SickChill installed"
touch /install/.sickchill.lock

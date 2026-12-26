#!/bin/bash
# Sick Gear Installer for swizzin
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

user=$(_get_master_username)

sickbeard_no_rival sickgear

#minver 3.7.2
apt_install git openssl libssl-dev python3 python3-dev python3-venv
python3_venv "${user}" sickgear

echo_progress_start "Installing python requirements"
python3_app_packages sickgear || {
    echo_error "SickGear's python dependencies failed to install, see $log"
    exit 1
}
echo_progress_done

install_rar

echo_progress_start "Cloning Sickgear"
sickbeard_checkout sickgear SickGear https://github.com/SickGear/SickGear.git "$user"
echo_progress_done

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/sickgear.service << SRS
[Unit]
Description=SickGear
After=syslog.target network.target

[Service]
User=${user}
Group=${user}
$(unit_sandbox full)
$(unit_hide_keys "$user")
ExecStart=/opt/.venv/sickgear/bin/python /opt/sickgear/sickgear.py -q --nolaunch --datadir=/opt/sickgear
Restart=on-failure
RestartSec=10


[Install]
WantedBy=multi-user.target
SRS
# its port answers no other machine or local account until the install has set its login and address
firststart_offline sickgear 8081
sickbeard_port_back sickgear
systemctl enable -q --now sickgear 2>&1 | tee -a "$log"
sleep 5
# Restart because first start doesn't always generate the config.ini
systemctl restart sickgear
# Sleep to allow time for background processes
sleep 10
echo_progress_done "Started Sickgear"

echo_progress_start "Setting the SickGear login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
# a kept config.ini may hold a login swizzin cannot rewrite (encrypted): it is kept
if ! sickbeard_set_login sickgear "$user" "$(_get_user_password "$user")"; then
    sickbeard_has_login sickgear || install_no_login sickgear SickGear sickgear
    echo_warn "SickGear keeps the login it already has: it could not be made the master's (see $log)"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/sickgear.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SickGear will run on port 8081"
fi
firststart_online sickgear
app_must_start SickGear sickgear sickbeard_answers sickgear

echo_success "Sickgear installed"
touch /install/.sickgear.lock

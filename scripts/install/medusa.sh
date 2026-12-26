#! /bin/bash
# Medusa installer for swizzin
# Author: liara

user=$(_get_master_username)
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_no_rival medusa

apt_install git openssl libssl-dev python3 python3-venv

python3_venv "${user}" medusa

install_rar

echo_progress_start "Cloning medusa source code"
sickbeard_checkout medusa Medusa https://github.com/pymedusa/Medusa.git "$user"
echo_progress_done

echo_progress_start "Installing systemd service"

cat > /etc/systemd/system/medusa.service << MSD
[Unit]
Description=Medusa
After=syslog.target network.target

[Service]
Type=forking
GuessMainPID=no
User=${user}
Group=${user}
NoNewPrivileges=yes
$(unit_hide_keys "$user")
ExecStart=/opt/.venv/medusa/bin/python3 /opt/medusa/SickBeard.py -q --daemon --nolaunch --datadir=/opt/medusa
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10


[Install]
WantedBy=multi-user.target
MSD

# its port answers no other machine or local account until the install has set its login and address
firststart_offline medusa 8081
systemctl enable -q --now medusa 2>&1 | tee -a "$log"
echo_progress_done "Medusa started"

echo_progress_start "Setting the Medusa login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
# a kept config.ini may hold a login swizzin cannot rewrite (encrypted): it is kept
if ! sickbeard_set_login medusa "$user" "$(_get_user_password "$user")"; then
    sickbeard_has_login medusa || install_no_login medusa Medusa medusa
    echo_warn "Medusa keeps the login it already has: it could not be made the master's (see $log)"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/medusa.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_warn_open Medusa "http://<your server>:8081"
fi
firststart_online medusa
if ! wait_http http://127.0.0.1:8081/ 300; then
    echo_error "Medusa did not start (journalctl -u medusa)"
    exit 1
fi

echo_success "Medusa installed"
touch /install/.medusa.lock

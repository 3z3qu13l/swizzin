#!/bin/bash
# Sick Gear Installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

disable_rival_apps sickgear medusa sickchill

#minver 3.7.2
apt_install git openssl libssl-dev python3 python3-pip python3-dev python3-venv
python3_venv ${user} sickgear

echo_progress_start "Installing python requirements"
python3_venv_run sickgear pip3 install lxml regex scandir soupsieve cheetah3 >> $log 2>&1 || {
    echo_error "SickGear's python dependencies failed to install, see $log"
    exit 1
}
echo_progress_done

install_rar

echo_progress_start "Cloning Sickgear"
# a checkout box remove kept, with the settings and database in it, is used again
if [[ -d /opt/sickgear/.git ]]; then
    git_update_kept /opt/sickgear
elif ! git clone https://github.com/SickGear/SickGear.git /opt/sickgear >> ${log} 2>&1; then
    # a folder left by an earlier install that failed later makes git clone refuse
    echo_error "Could not clone SickGear into /opt/sickgear, see ${log}. If /opt/sickgear is left from an earlier attempt, delete it, then run box install sickgear again"
    exit 1
fi
chown -R $user:$user /opt/sickgear
echo_progress_done

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/sickgear.service << SRS
[Unit]
Description=SickGear
After=syslog.target network.target

[Service]
User=${user}
Group=${user}
ExecStart=/opt/.venv/sickgear/bin/python /opt/sickgear/sickgear.py -q --nolaunch --datadir=/opt/sickgear
Restart=on-failure
RestartSec=10


[Install]
WantedBy=multi-user.target
SRS
# its port answers no other machine until the install has set its login and address
firststart_offline sickgear
systemctl enable -q --now sickgear 2>&1 | tee -a $log
sleep 5
# Restart because first start doesn't always generate the config.ini
systemctl restart sickgear
# Sleep to allow time for background processes
sleep 10
echo_progress_done "Started Sickgear"

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard
echo_progress_start "Setting the SickGear login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if ! sickbeard_set_login sickgear "$user" "$(_get_user_password "$user")"; then
    echo_warn "SickGear has no login of its own (see $log): set one in its Settings > General > Interface"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/sickgear.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SickGear will run on port 8081"
fi
firststart_online sickgear

echo_success "Sickgear installed"
touch /install/.sickgear.lock

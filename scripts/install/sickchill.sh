#!/bin/bash
# SickChill installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

disable_rival_apps sickchill medusa sickgear

LIST='git python3-dev python3-venv python3-pip'
apt_install $LIST
python3_venv ${user} sickchill

echo_progress_start "Cloning SickChill"
# a checkout box remove kept, with the settings and database in it, is used again
if [[ -d /opt/sickchill/.git ]]; then
    git_update_kept /opt/sickchill
elif ! git clone https://github.com/SickChill/SickChill.git /opt/sickchill >> ${log} 2>&1; then
    # a folder left by an earlier install that failed later makes git clone refuse
    echo_error "Could not clone SickChill into /opt/sickchill, see ${log}. If /opt/sickchill is left from an earlier attempt, delete it, then run box install sickchill again"
    exit 1
fi
chown -R $user: /opt/sickchill
echo_progress_done

echo_progress_start "Installing SickChill dependencies with pip"
{
    sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install 'setuptools<71'" &&
        sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install 'stevedore<5.2'" &&
        sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install appdirs /opt/sickchill/"
} >> $log 2>&1 || {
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
ExecStart=/opt/.venv/sickchill/bin/python3 /opt/sickchill/SickChill.py -q --daemon --nolaunch --datadir=/opt/sickchill
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10


[Install]
WantedBy=multi-user.target
SCSD

# its port answers no other machine until the install has set its login and address
firststart_offline sickchill
systemctl enable -q --now sickchill 2>&1 | tee -a $log
echo_progress_done "Sickchill started"

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard
echo_progress_start "Setting the SickChill login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if ! sickbeard_set_login sickchill "$user" "$(_get_user_password "$user")"; then
    echo_warn "SickChill has no login of its own (see $log): set one in its Settings > General > Interface"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/sickchill.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SickChill will run on port 8081"
fi
firststart_online sickchill

echo_success "SickChill installed"
touch /install/.sickchill.lock

#! /bin/bash
# Medusa installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

disable_rival_apps medusa sickgear sickchill

apt_install git openssl libssl-dev python3 python3-venv

python3_venv ${user} medusa

install_rar

echo_progress_start "Cloning medusa source code"
cd /opt/ || exit 1
# a checkout box remove kept, with the settings and database in it, is used again
if [[ -d /opt/medusa/.git ]]; then
    git_update_kept /opt/medusa
elif ! git clone https://github.com/pymedusa/Medusa.git medusa >> ${log} 2>&1; then
    # a folder left by an earlier install that failed later makes git clone refuse
    echo_error "Could not clone Medusa into /opt/medusa, see ${log}. If /opt/medusa is left from an earlier attempt, delete it, then run box install medusa again"
    exit 1
fi
chown -R ${user}:${user} medusa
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
ExecStart=/opt/.venv/medusa/bin/python3 /opt/medusa/SickBeard.py -q --daemon --nolaunch --datadir=/opt/medusa
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10


[Install]
WantedBy=multi-user.target
MSD

# its port answers no other machine until the install has set its login and address
firststart_offline medusa
systemctl enable -q --now medusa 2>&1 | tee -a $log
echo_progress_done "Medusa started"

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard
echo_progress_start "Setting the Medusa login (the master's)"
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if ! sickbeard_set_login medusa "$user" "$(_get_user_password "$user")"; then
    echo_warn "Medusa has no login of its own (see $log): set one in its Settings > General > Interface"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/medusa.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "Medusa will run on port 8081"
fi
firststart_online medusa

echo_success "Medusa installed"
touch /install/.medusa.lock

#!/bin/bash
# SickChill installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/pyenv
. /etc/swizzin/sources/functions/pyenv
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [[ $(systemctl is-active medusa) == "active" ]]; then
    active=medusa
fi

if [[ $(systemctl is-active sickgear) == "active" ]]; then
    active=sickgear
fi

if [[ -n $active ]]; then
    echo_info "SickChill and Medusa and Sickgear cannot be active at the same time.\nDo you want to disable $active and continue with the installation?\nDon't worry, your install will remain at /opt/$active"
    if ask "Do you want to disable $active?" Y; then
        disable=yes
    fi
    if [[ $disable == "yes" ]]; then
        echo_progress_start "Disabling service"
        systemctl disable -q --now ${active}
        echo_progress_done
    else
        exit 1
    fi
fi

LIST='git python3-dev python3-venv python3-pip'
apt_install $LIST
python3_venv ${user} sickchill

echo_progress_start "Cloning SickChill"
git clone https://github.com/SickChill/SickChill.git /opt/sickchill >> ${log} 2>&1
chown -R $user: /opt/sickchill
echo_progress_done

echo_progress_start "Installing SickChill dependencies with pip"
sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install 'setuptools<71'" >> $log 2>&1
sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install 'stevedore<5.2'" >> $log 2>&1
sudo -u ${user} bash -c "/opt/.venv/sickchill/bin/pip3 install appdirs /opt/sickchill/" >> $log 2>&1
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


[Install]
WantedBy=multi-user.target
SCSD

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
    # Wait for SickChill to generate config.ini on first launch
    timeout=10
    while [[ ! -f /opt/sickchill/config.ini ]] && ((timeout-- > 0)); do
        sleep 1
    done
    bash /usr/local/bin/swizzin/nginx/sickchill.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "SickChill will run on port 8081"
fi

echo_success "SickChill installed"
touch /install/.sickchill.lock

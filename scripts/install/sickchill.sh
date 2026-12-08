#!/bin/bash
# SickChill installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/pyenv
. /etc/swizzin/sources/functions/pyenv
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

active=()
for rival in medusa sickgear; do
    if [[ $(systemctl is-active "$rival") == "active" ]]; then
        active+=("$rival")
    fi
done

if [[ ${#active[@]} -gt 0 ]]; then
    case ${SICKCHILL_DISABLE_OTHER,,} in
        yes | no) SICKCHILL_DISABLE_OTHER=${SICKCHILL_DISABLE_OTHER,,} ;;
        "")
            echo_info "SickChill and Medusa and Sickgear cannot be active at the same time.\nDo you want to disable ${active[*]} and continue with the installation?\nDon't worry, your install will remain in /opt"
            if ask "Do you want to disable ${active[*]}?" Y; then
                SICKCHILL_DISABLE_OTHER=yes
            fi
            ;;
        *) echo_warn "SICKCHILL_DISABLE_OTHER must be yes or no; \"$SICKCHILL_DISABLE_OTHER\" is read as no" ;;
    esac
    if [[ $SICKCHILL_DISABLE_OTHER == "yes" ]]; then
        echo_progress_start "Disabling service"
        systemctl disable -q --now "${active[@]}" >> "${log}" 2>&1
        echo_progress_done
    else
        echo_error "${active[*]} running; set SICKCHILL_DISABLE_OTHER=yes to disable it and install SickChill"
        exit 1
    fi
fi

LIST='git python3-dev python3-venv python3-pip'
apt_install $LIST
echo_progress_start "Installing venv for sickchill"
python3 -m venv /opt/.venv/sickchill >> ${log} 2>&1
echo_progress_done

chown -R ${user}: /opt/.venv/sickchill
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

#! /bin/bash
# Medusa installer for swizzin
# Author: liara

user=$(cut -d: -f1 < /root/.master.info)
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

active=()
for rival in sickgear sickchill; do
    if [[ $(systemctl is-active "$rival") == "active" ]]; then
        active+=("$rival")
    fi
done

if [[ ${#active[@]} -gt 0 ]]; then
    case ${MEDUSA_DISABLE_OTHER,,} in
        yes | no) MEDUSA_DISABLE_OTHER=${MEDUSA_DISABLE_OTHER,,} ;;
        "")
            echo_info "SickChill and Medusa and Sickgear cannot be active at the same time.\nDo you want to disable ${active[*]} and continue with the installation?\nDon't worry, your install will remain in /opt"
            if ask "Do you want to disable ${active[*]}?" Y; then
                MEDUSA_DISABLE_OTHER=yes
            fi
            ;;
        *) echo_warn "MEDUSA_DISABLE_OTHER must be yes or no; \"$MEDUSA_DISABLE_OTHER\" is read as no" ;;
    esac
    if [[ $MEDUSA_DISABLE_OTHER == "yes" ]]; then
        echo_progress_start "Disabling service"
        systemctl disable -q --now "${active[@]}" >> "${log}" 2>&1
        echo_progress_done
    else
        echo_error "${active[*]} running; set MEDUSA_DISABLE_OTHER=yes to disable it and install Medusa"
        exit 1
    fi
fi

mkdir -p /opt/.venv
chown ${user}: /opt/.venv

apt_install git-core openssl libssl-dev python3 python3-venv

# maybe TODO pyenv this up and down?
echo_progress_start "Making venv for medusa"
python3 -m venv /opt/.venv/medusa
chown -R ${user}: /opt/.venv/medusa
echo_progress_done

install_rar

echo_progress_start "Cloning medusa source code"
cd /opt/
git clone https://github.com/pymedusa/Medusa.git medusa >> ${log} 2>&1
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
ExecStop=-/bin/kill -HUP


[Install]
WantedBy=multi-user.target
MSD

systemctl enable -q --now medusa 2>&1 | tee -a $log
echo_progress_done "Medusa started"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/medusa.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "Medusa will run on port 8081"
fi

echo_success "Medusa installed"
touch /install/.medusa.lock

#!/bin/bash

if [[ -f /install/.calibreweb.lock ]]; then
    # pip used to run as root here, leaving root's files in the venv of the calibreweb user
    chown -R calibreweb: /opt/.venv/calibreweb
    #shellcheck source=sources/functions/pyenv
    . /etc/swizzin/sources/functions/pyenv
    # python3_check_reqs needs pip 22.2+ (--report): a venv made on Debian 11 or Ubuntu 20.04/22.04 has an older one
    pip_version=$(python3_venv_run calibreweb pip -V | cut -d' ' -f2)
    if dpkg --compare-versions "$pip_version" lt "23.0"; then
        echo_progress_start "Upgrading pip for Calibre Web"
        python3_venv_run calibreweb pip install --upgrade pip >> ${log} 2>&1
        echo_progress_done
    fi

    if ! python3_check_reqs calibreweb /opt/calibreweb/requirements.txt; then
        echo_progress_start "Updating Calibre Web requirements"
        python3_venv_run calibreweb pip install -r /opt/calibreweb/requirements.txt >> ${log} 2>&1
        if systemctl is-enabled calibreweb > /dev/null 2>&1 &&
            [[ "$(tail -n 1 /opt/calibreweb/calibre-web.log | grep -c 'webserver stop (restart=True)')" -eq 1 ]]; then
            systemctl restart calibreweb
        fi
        echo_progress_done
    fi

    if [[ -f /etc/nginx/apps/calibreweb.conf ]]; then
        if ! grep -q -- "proxy_buffer_size" /etc/nginx/apps/calibreweb.conf; then
            echo_progress_start "Updating Calibre Web nginx config"
            bash /usr/local/bin/swizzin/nginx/calibreweb.sh
            systemctl reload nginx
            echo_progress_done
        fi
    fi
fi

#!/bin/bash

if [[ -f /install/.calibreweb.lock ]]; then
    # Installs made before December 2026 could leave calibre-web's admin on its default password, admin123
    #shellcheck source=sources/functions/calibreweb
    . /etc/swizzin/sources/functions/calibreweb
    [[ -f /opt/calibreweb/app.db ]] && cw_state=$(calibreweb_admin_state)
    if [[ $cw_state == default ]]; then
        cw_owner=$(swizdb get calibre/library_user 2> /dev/null || _get_master_username)
        cw_pass=$(_get_user_password "$cw_owner")
        cw_active=$(systemctl is-active calibreweb)
        systemctl stop calibreweb
        if [[ -n $cw_pass ]] && printf '%s' "$cw_pass" | calibreweb_set_admin "" >> "$log" 2>&1; then
            echo_warn "calibre-web's admin had the default password admin123: log in as admin with the password of $cw_owner"
        else
            echo_warn "calibre-web's admin still has the default password admin123 (see $log): change it in calibre-web's settings now"
        fi
        [[ $cw_active == active ]] && systemctl start calibreweb
    elif [[ -f /opt/calibreweb/app.db && $cw_state != changed ]]; then
        echo_warn "Could not check whether calibre-web's admin still has the default password admin123 (see $log): make sure admin123 no longer logs in"
    fi
    # pip used to run as root here, leaving root's files in the venv of the calibreweb user
    chown -R calibreweb: /opt/.venv/calibreweb
    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python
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

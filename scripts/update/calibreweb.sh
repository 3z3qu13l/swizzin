#!/bin/bash

if [[ -f /install/.calibreweb.lock ]]; then
    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python
    if ! python3_check_reqs calibreweb /opt/calibreweb/requirements.txt; then
        echo_progress_start "Updating Calibre Web requirements"
        python3_venv_run calibreweb pip install -r /opt/calibreweb/requirements.txt >> ${log} 2>&1
        if systemctl is-enabled calibreweb > /dev/null 2>&1 &&
            [[ "$(tail -n 1 /opt/calibreweb/calibre-web.log | grep -c 'webserver stop (restart=True)')" -eq 1 ]]; then
            systemctl restart calibreweb
        fi
        echo_progress_done
    fi
    # an install from before #351 has PyDrive2, whose old pyOpenSSL fails on the cryptography above
    if ! python3_venv_run calibreweb python3 -c 'import OpenSSL' > /dev/null 2>&1 &&
        python3_venv_run calibreweb pip show -q pyOpenSSL > /dev/null 2>&1; then
        echo_progress_start "Removing Calibre Web's Google Drive package and its pyOpenSSL, which stop it from starting"
        python3_venv_run calibreweb pip uninstall -y PyDrive2 pyOpenSSL >> "${log}" 2>&1 ||
            echo_warn "Could not remove PyDrive2 and pyOpenSSL from Calibre Web, see ${log}"
        systemctl try-restart calibreweb
        echo_progress_done
    fi
fi

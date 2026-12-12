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
fi

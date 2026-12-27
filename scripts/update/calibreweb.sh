#!/bin/bash

if [[ -f /install/.calibreweb.lock ]]; then
    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python
    if ! python3_check_reqs calibreweb /opt/calibreweb/requirements.txt; then
        echo_progress_start "Updating Calibre Web requirements"
        # pip downloads and builds: longer than _limit_user_commands lets a user's command run. Cut midway, it leaves
        # calibre-web without a package it had
        # shellcheck disable=SC2034 # read by the runuser it exports
        user_limit=3600
        if python3_app_packages calibreweb; then
            systemctl try-restart calibreweb
        else
            echo_warn "Could not update Calibre Web's requirements, see ${log}"
        fi
        echo_progress_done
    fi
fi

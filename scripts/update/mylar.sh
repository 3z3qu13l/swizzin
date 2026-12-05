#!/bin/bash
#
# Mylar Updater
# Author: Brett
# Copyright (C) 2022 Swizzin

# shellcheck disable=SC2154 # log is exported by globals.sh
if [[ -f /install/.mylar.lock ]]; then
    mylar_owner="$(swizdb get mylar/owner)"
    # Installs on Python 3.12+ do not start: Mylar's bundled natsort needs distutils, which setuptools provides
    if ! sudo -u "${mylar_owner}" /opt/.venv/mylar/bin/python3 -c 'import distutils' > /dev/null 2>&1; then
        echo_progress_start "Adding setuptools to Mylar's environment"
        sudo -u "${mylar_owner}" /opt/.venv/mylar/bin/pip install setuptools >> "${log}" 2>&1
        # it stopped at startup, so try-restart would leave it down
        if systemctl -q is-enabled mylar; then systemctl restart mylar; fi
        echo_progress_done
    fi
fi

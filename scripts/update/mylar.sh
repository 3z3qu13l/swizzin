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
    # installs before December 2026 turned its login off (authentication = 0): it gets its owner's, once (swizdb
    # mylar/login-migrated), so that a login the admin turns off later is left off
    #shellcheck source=sources/functions/mylar
    . /etc/swizzin/sources/functions/mylar
    if swizdb get mylar/login-migrated > /dev/null 2>&1; then
        :
    elif mylar_has_login "${mylar_owner}"; then
        swizdb set mylar/login-migrated 1
    else
        echo_progress_start "Turning on the Mylar login (its owner's)"
        if mylar_set_login "${mylar_owner}" "$(_get_user_password "${mylar_owner}")" own; then
            swizdb set mylar/login-migrated 1
        else
            echo_warn "Mylar still has no login of its own (see ${log}): set one in its Settings > Web Interface"
        fi
        echo_progress_done
    fi
fi

#!/bin/bash
# /opt/.venv belonged to the user of the last Python app installed, who could swap the venv of any other app
# (the panel's included). Each venv keeps its owner: only the folder holding them goes back to root.
if [[ -d /opt/.venv && ! -L /opt/.venv ]]; then
    if [[ $(stat -c %u /opt/.venv) != 0 ]]; then
        chown root: /opt/.venv
        chmod 0755 /opt/.venv
        echo_info "/opt/.venv now belongs to root, each app keeps its own venv in it"
    fi
    # swizzin never makes links there: one may point an app at a venv its owner did not build
    links=$(find /opt/.venv -mindepth 1 -maxdepth 1 -type l)
    if [[ -n $links ]]; then
        echo_warn "Links in /opt/.venv, check where they point (ls -la /opt/.venv): ${links//$'\n'/, }"
    fi
fi

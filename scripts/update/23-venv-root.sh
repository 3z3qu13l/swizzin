#!/bin/bash
# swizzin never makes links in /opt/.venv: one may point an app at a venv its owner did not build
if [[ -d /opt/.venv && ! -L /opt/.venv ]]; then
    links=$(find /opt/.venv -mindepth 1 -maxdepth 1 -type l)
    if [[ -n $links ]]; then
        echo_warn "Links in /opt/.venv, check where they point (ls -la /opt/.venv): ${links//$'\n'/, }"
    fi
fi

#!/usr/bin/env bash

if [[ ! -f /install/.lounge.lock ]]; then
    echo_error "lounge does not appear to be installed!"
    exit 1
fi

if [[ $(systemctl is-active lounge) == "active" ]]; then
    wasActive="true"
    echo_progress_start "Shutting down lounge"
    systemctl stop lounge
    echo_progress_done
fi

if ! command -v yarn > /dev/null 2>&1; then
    #shellcheck source=sources/functions/npm
    . /etc/swizzin/sources/functions/npm
    yarn_install
fi

if ! /usr/bin/yarn --non-interactive global upgrade thelounge >> "$log" 2>&1; then
    echo_error "Lounge failed to update, please investigate the logs"
    exit 1
fi

if [[ $wasActive = "true" ]]; then
    echo_progress_start "Restarting lounge"
    systemctl start lounge
    echo_progress_done
fi
echo_success "The Lounge upgraded"

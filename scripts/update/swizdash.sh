#!/bin/bash
# swizdash: the hardened service and the request limit of its port reach existing installs
[[ -f /install/.swizdash.lock ]] || exit 0

if ! grep -qs '^ProtectKernelTunables=' /etc/systemd/system/swizdash.service; then
    echo_progress_start "Hardening the swizdash service"
    #shellcheck source=sources/functions/swizdash
    . /etc/swizzin/sources/functions/swizdash
    swizdash_units
    systemctl daemon-reload
    # a swizdash the admin stopped or disabled stays so
    systemctl try-restart swizdash
    echo_progress_done
fi

# box remove nginx deleted the site: box install nginx writes it again
if [[ -f /etc/nginx/sites-enabled/swizdash ]] && ! grep -q 'limit_req zone=swizdash ' /etc/nginx/sites-enabled/swizdash; then
    echo_progress_start "Limiting password guessing on the swizdash port"
    bash /usr/local/bin/swizzin/nginx/swizdash.sh && systemctl reload nginx
    echo_progress_done
fi

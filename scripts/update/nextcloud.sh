#!/bin/bash
# Nextcloud installed before December 2026 and never set up: its setup page makes admin whoever opens it first.
# It answers only on the server itself until the setup is done

conf=/etc/nginx/apps/nextcloud.conf
marker='# swizzin: until the setup is done'
if [[ -f /install/.nextcloud.lock && -f $conf ]] &&
    ! grep -q "'installed' => true" /srv/nextcloud/config/config.php 2> /dev/null &&
    ! grep -qF -- "$marker" "$conf"; then
    backup=$(mktemp)
    cp -p "$conf" "$backup"
    sed -i "/^location \^~ \/nextcloud {\$/a\\    allow 127.0.0.1; allow ::1; deny all; $marker" "$conf"
    if grep -qF -- "$marker" "$conf" && nginx -t >> "$log" 2>&1; then
        systemctl reload nginx
        echo_warn "Nextcloud was never set up and its setup page was open to anyone: it now answers only on this server. Finish the setup from the server (an SSH tunnel to https://127.0.0.1/nextcloud), then run: sed -i '/$marker\$/d' $conf && systemctl reload nginx. Or run box remove nextcloud and install it again"
    else
        cp -p "$backup" "$conf"
        echo_warn "Nextcloud was never set up and its setup page is open to anyone, and swizzin could not close it (see $log): run box remove nextcloud, then install it again"
    fi
    rm -f "$backup"
fi

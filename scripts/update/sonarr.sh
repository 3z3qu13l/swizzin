#!/bin/bash
if [[ -f /install/.sonarr.lock ]]; then
    if [[ -f /install/.nginx.lock ]]; then
        if grep -q "8989/sonarr" /etc/nginx/apps/sonarr.conf || ! grep -q "proxy_read_timeout" /etc/nginx/apps/sonarr.conf; then
            echo_progress_start "Upgrading nginx config for Sonarr"
            bash /etc/swizzin/scripts/nginx/sonarr.sh
            systemctl reload nginx -q
            echo_progress_done "Nginx config for Sonarr upgraded"
        fi
    fi
fi

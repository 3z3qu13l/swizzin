#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if nextcloud is reachable via nginx"
    # Without the site password, which Nextcloud takes as a login of its own. status.php answers 400 to a host
    # Nextcloud does not trust, and 500 with the database down
    host=$(sed -n "/'trusted_domains'/,/)/ s/^\s*0 => '\([^']*\)'.*/\1/p" /srv/nextcloud/config/config.php 2> /dev/null)
    curl -sSfk --connect-timeout 10 --max-time 30 -H "Host: ${host:-localhost}" https://127.0.0.1/nextcloud/status.php -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1/nextcloud/status.php failed"
        BAD="true"
    }
else
    echo_warn "Nextcloud cannot be reached without nginx"
    BAD="true"
fi

evaluate_bad "nextcloud"

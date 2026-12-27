#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

if require_nginx "Nextcloud"; then
    echo_log_only "Checking if nextcloud is reachable via nginx"
    # Without the site password, which Nextcloud takes as a login of its own. status.php answers 400 to a host
    # Nextcloud does not trust, and 500 with the database down
    host=$(_read_owned /srv/nextcloud/config/config.php | sed -n "/'trusted_domains'/,/)/ s/^\s*0 => '\([^']*\)'.*/\1/p")
    curl -sSfk --connect-timeout 10 --max-time 30 -H "Host: ${host:-localhost}" https://127.0.0.1/nextcloud/status.php -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1/nextcloud/status.php failed"
        BAD="true"
    }
else
    BAD="true"
fi

# an install before Nextcloud had an account of its own keeps www-data, which owns its files
if id -u swizzin-nextcloud > /dev/null 2>&1; then
    check_php_account nextcloud "Nextcloud" || BAD="true"
    if _test_as www-data -r /srv/nextcloud/config/config.php; then
        echo_warn "nginx's account can read Nextcloud's passwords in /srv/nextcloud/config/config.php"
        BAD="true"
    fi
fi

# its administration page refuses to update it when a file is not its account's, or for a folder it does not know
dir=$(realpath /srv/nextcloud)
owner=$(stat -L -c %U:%G "$dir/config")
if [[ $owner == root:* ]]; then
    echo_warn "Nextcloud cannot update itself: its config folder, $dir/config, belongs to root. Give it back to the account its PHP runs as, then run box test nextcloud again"
    BAD="true"
elif [[ -n $(find "$dir" -path "$dir/data" -prune -o ! -user "${owner%:*}" -print -quit) ]]; then
    echo_warn "Nextcloud cannot update itself: some of its files are not its account's (copied or restored as root, for example). Run:\nfind $dir -path $dir/data -prune -o ! -user ${owner%:*} -execdir chown -h $owner {} +"
    BAD="true"
fi
if [[ -d $dir/assets ]]; then
    echo_warn "Nextcloud cannot update itself: it does not know the folder $dir/assets. Move it away"
    BAD="true"
fi

# an install made before this cache has none
if [[ -f /etc/systemd/system/swizzin-nextcloud-redis.service ]]; then
    check_service swizzin-nextcloud-redis || BAD="true"
fi

# an install made before this timer runs these jobs when someone opens a page
if [[ -f /etc/systemd/system/swizzin-nextcloud-cron.timer ]]; then
    check_service swizzin-nextcloud-cron.timer || BAD="true"
    if systemctl -q is-failed swizzin-nextcloud-cron; then
        echo_warn "Nextcloud's background jobs fail (journalctl -u swizzin-nextcloud-cron)"
        BAD="true"
    fi
fi

evaluate_bad "nextcloud"

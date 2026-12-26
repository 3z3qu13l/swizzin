#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent

# _share_page <link>: prints the page of a public share link, then its status on its own line
_share_page() {
    curl -sk --connect-timeout 10 --max-time 30 -w '\n%{http_code}' "https://127.0.0.1/fancyindex/share.php/$1" 2>> "$log"
}

require_nginx "ruTorrent" || BAD="true"
check_nginx "rutorrent" || BAD="true"

if [[ -f /install/.nginx.lock ]]; then
    readarray -t users < <(_get_user_list)
    for user in "${users[@]}"; do
        set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
        echo_log_only "Checking that ruTorrent reaches the rTorrent of $user"
        # the page is static: httprpc's totals go through PHP to the user's rTorrent, and answer 500 when either is down.
        # Sent as an API client sends it, without Origin or Referer. The password goes to curl on stdin, out of the process list
        url=https://127.0.0.1/rutorrent/plugins/httprpc/action.php
        if ! _curl_user_config "$user" | curl -sSfk --connect-timeout 10 --max-time 30 -K - -d mode=ttl "$url" -o /dev/null >> "$log" 2>&1; then
            echo_warn "ruTorrent could not log in to or reach the rTorrent of $user"
            BAD="true"
        # what a page of another site would send: its CSRF check refuses it
        elif code=$(_curl_user_config "$user" | curl -sk --connect-timeout 10 --max-time 30 -K - -H 'Origin: https://evil.example' -d mode=ttl "$url" -o /dev/null -w '%{http_code}' 2>> "$log") && [[ $code != 403 ]]; then
            echo_warn "ruTorrent answered $code, not 403, to a request from another site with the login of $user"
            BAD="true"
        fi
        # shellcheck disable=SC2016 # PHP's variables
        if [[ $(rutorrent_web_account) == rutorrent ]] && ! (cd / && runuser -u rutorrent -- php -d realpath_cache_size=0 -r '
            $_SERVER["REMOTE_USER"] = $argv[1];
            require "/etc/php/swizzin-rutorrent-prepend.php";
            exit($rootPath === "/srv/rutorrent" && @is_dir("/srv/rutorrent/share/users/$argv[1]") && !@is_dir("/srv/rutorrent/share/users") ? 0 : 1);' "$user") >> "$log" 2>&1; then
            echo_warn "The ruTorrent of $user does not find its own folder or their profile, or can open the other users': run box update"
            BAD="true"
        fi
    done

    # the requests above ran ruTorrent's PHP, whose process stays a minute: its account tells what the running nginx does,
    # which the conf alone does not
    if [[ ! -f /etc/nginx/apps/rutorrent.conf ]]; then
        echo_warn "ruTorrent is not served by /etc/nginx/apps/rutorrent.conf: the account its PHP runs under is not checked"
    elif [[ $(rutorrent_web_account) != rutorrent ]]; then
        echo_warn "ruTorrent runs as www-data, the account of the other PHP apps: a flaw in one of them reaches every user's rTorrent. Run box update. If an account named rutorrent exists that swizzin did not create, rename it first"
        BAD="true"
    elif ! pgrep -u rutorrent php-fpm > /dev/null; then
        echo_warn "The running nginx does not send ruTorrent to its own PHP account: check nginx -t, then systemctl reload nginx"
        BAD="true"
    fi

    # the users' settings and tracker logins are there. A file name: the folders answer 403 without that rule too
    for folder in conf share; do
        code=$(_curl_user_config "$(_get_master_username)" | curl -sk --connect-timeout 10 --max-time 30 -K - "https://127.0.0.1/rutorrent/${folder}/swizzin-test" -o /dev/null -w '%{http_code}' 2>> "$log")
        if [[ $code != 403 ]]; then
            echo_warn "nginx answered $code, not 403, under /rutorrent/${folder}/: the users' ruTorrent settings may be readable by the others. Run box upgrade nginx"
            BAD="true"
        fi
    done

    if [[ -d /srv/rutorrent/plugins/filemanager-share ]]; then
        # a link to a share that does not exist, sealed as the plugin does by the account that reads its key: ruTorrent opens
        # it and finds no file. An invented link is refused before, with another page
        # shellcheck disable=SC2016 # PHP's variables
        link=$(cd / && runuser -u "$(rutorrent_web_account)" -- php -r '
            require "/srv/rutorrent/plugins/filemanager-share/src/Crypt.php";
            Flm\Share\Crypt::setEncryptionKey((include "/srv/rutorrent/plugins/filemanager-share/conf.php")["key"]);
            echo Flm\Share\Crypt::encrypt(json_encode([$argv[1], str_repeat("0", 32)]));' "$(_get_master_username)" 2>> "$log")
        if [[ -z $link || $(_share_page "$link") != $'File not found\n404' ]]; then
            echo_warn "ruTorrent's public share links do not open (see $log and /var/log/rutorrent/errors.log): run box update, or install their plugin again with box rtx"
            BAD="true"
        fi
        if [[ $(_share_page invented) != $'No such file or it expired\n404' ]]; then
            echo_warn "ruTorrent does not refuse an invented share link as it should"
            BAD="true"
        fi
        check_login_limit -d pw=x "ruTorrent's share links" fancyindex/share.php/invented || BAD="true"
    fi
fi

# nginx starts without the socket of the public share links, which then answer 502
socket=$(sed -n 's|^ *fastcgi_pass unix:\(.*\);|\1|p' /etc/nginx/apps/rutorrent-public.conf 2> /dev/null)
if [[ -n $socket && ! -S $socket ]]; then
    echo_warn "The PHP socket of ruTorrent's public share links is missing: ${socket}"
    BAD=true
fi

evaluate_bad "rutorrent"

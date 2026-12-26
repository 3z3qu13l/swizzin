#!/bin/bash

# nginx 1.25.1+ deprecates "listen ... ssl http2" for "http2 on;": the sites get the new form, once per server block.
# Changes nothing when nginx -t already fails, and puts every site back when nginx -t rejects the result
function _nginx_http2_on() {
    local h2confs f i orig bak copied=1 restored=1
    readarray -t h2confs < <(grep -lsE '^\s*listen\s.*\sssl\s+http2\b' /etc/nginx/sites-enabled/*)
    ((${#h2confs[@]})) && nginx_http2_directive || return 0
    # shellcheck disable=SC2154 # log is exported by globals.sh
    if ! nginx -t >> "$log" 2>&1; then
        echo_warn "nginx -t already fails (see $log): ${h2confs[*]} keep their deprecated listen ... http2"
        return 0
    fi
    # on the same disk as the sites, not in a tmpfs
    bak=$(mktemp -d /root/.swizzin-nginx-http2.XXXXXX) || {
        echo_warn "Could not create a backup folder: ${h2confs[*]} keep their deprecated listen ... http2"
        return 0
    }
    for i in "${!h2confs[@]}"; do
        f=${h2confs[i]}
        orig="${bak}/${i}"
        # first pass: the server blocks that already have http2 on. Blocks are counted by their braces,
        # a count that goes wrong (a # or a brace inside quotes) leaves the sites as they are
        if ! cp "$f" "$orig" || ! awk '
            function scan(l) {
                l = $0; sub(/#.*/, "", l)
                if (!depth && l ~ /^[ \t]*server[ \t]*(\{|$)/) b++
                depth += gsub(/\{/, "", l) - gsub(/\}/, "", l)
                if (depth < 0) exit 1
            }
            FNR == 1 { depth = 0; b = 0 }
            NR == FNR { if (depth && /^[ \t]*http2[ \t]+on[ \t]*;/) has[b] = 1; scan(); next }
            { scan() }
            /^[ \t]*listen[ \t].*[ \t]ssl[ \t]+http2[ \t;]/ {
                sub(/[ \t]+http2/, ""); print
                if (!has[b]) { match($0, /^[ \t]*/); print substr($0, 1, RLENGTH) "http2 on;"; has[b] = 1 }
                next
            }
            { print }
            END { if (depth) exit 1 }
        ' "$orig" "$orig" > "${orig}.new" || [[ ! -s ${orig}.new ]]; then
            rm -rf "$bak"
            echo_warn "Could not rewrite ${f}: the sites keep their deprecated listen ... http2"
            return 0
        fi
    done
    echo_progress_start "Moving HTTP/2 from the listen lines to http2 on"
    for i in "${!h2confs[@]}"; do
        # copied through the path, not replaced: a site linked from sites-available stays linked
        cp "${bak}/${i}.new" "${h2confs[i]}" || {
            copied=0
            break
        }
    done
    if ((copied)) && nginx -t >> "$log" 2>&1; then
        rm -rf "$bak"
        echo_progress_done
        return 0
    fi
    for i in "${!h2confs[@]}"; do
        cp "${bak}/${i}" "${h2confs[i]}" || restored=0
    done
    if ((restored)); then
        rm -rf "$bak"
        echo_warn "nginx rejected http2 on: ${h2confs[*]} kept as they were"
    else
        echo_warn "nginx rejected http2 on and some sites could not be put back: their originals are in ${bak}"
    fi
    echo_progress_done
}

# One checksum of every file and link under the given folders, to tell whether this update changed them
function _nginx_conf_sum() {
    find "$@" \( -type f -o -type l \) -printf '%p %l\n' -exec sha256sum {} + 2> /dev/null | sort | sha256sum
}

function update_nginx() {
    local php_before nginx_before listing loc
    #shellcheck source=sources/functions/nginx
    . /etc/swizzin/sources/functions/nginx
    php_before=$(_nginx_conf_sum /etc/php)
    nginx_before=$(_nginx_conf_sum /etc/nginx)
    # Install missing nginx packages
    LIST=(php-fpm php-cli php-dev php-xml php-curl php-xmlrpc php-json php-mbstring php-zip)
    apt_install "${LIST[@]}"
    # Include php functions and set vars
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    phpversion=$(php_service_version)
    # php-opcache is a virtual package on Debian 13, which apt_install always takes for missing: its versioned one is checked.
    # PHP 8.5 (resolute) builds opcache in, there is no php-opcache package any more
    if [[ $(_os_codename) != resolute ]] && ! check_installed "php${phpversion}-opcache"; then
        apt_install php-opcache
    fi
    cd /etc/php || return 1
    phpv=$(find . -mindepth 1 -maxdepth 1 -type d -printf '%f\n')
    # Reconfigure php.ini for php-fpm, enable opcache php module, set environment PATH var for php
    for version in $phpv; do
        if [[ -f /etc/php/$version/fpm/php.ini ]]; then
            if php_fpm_settings "$version"; then
                echo_info "Updated the config of PHP $version"
            fi
            [[ -f /etc/php/$version/mods-available/opcache.ini ]] && phpenmod -v "$version" opcache
        fi
    done

    # swizzin's own confs follow the current PHP. An admin's site may want another version: it follows only once that one
    # is gone. A socket with another name is a pool of the admin's
    mapfile -t fcgis < <(grep -rlE 'fastcgi_pass unix:/run/php/php[0-9.]+-fpm\.sock;' /etc/nginx)
    for f in "${fcgis[@]}"; do
        mapfile -t versions < <(grep -oP 'fastcgi_pass unix:/run/php/php\K[0-9.]+(?=-fpm\.sock;)' "$f" | sort -u)
        for version in "${versions[@]}"; do
            [[ $version != "$phpversion" ]] || continue
            [[ $f =~ ^/etc/nginx/apps/(fancyindex|librespeed|nextcloud|organizr|rutorrent)\.conf$ || ! -x /usr/sbin/php-fpm$version ]] || continue
            echo_progress_start "Moving ${f} from PHP ${version} to PHP ${phpversion}"
            sed -i "s#fastcgi_pass unix:/run/php/php${version//./\\.}-fpm\.sock;#fastcgi_pass unix:/run/php/php${phpversion}-fpm.sock;#g" "$f"
            echo_progress_done
        done
    done

    #shellcheck source=sources/functions/fancyindex
    . /etc/swizzin/sources/functions/fancyindex
    # the header loads the theme with its version in the URLs
    if ! grep -qs "?v=${fancyindex_version}\"" /srv/fancyindex/flat-theme/header.html; then
        echo_progress_start "Updating fancyindex theme"
        # the snippet keeps the former theme until the new one is in place
        download_theme && cat_config
        echo_progress_done
    fi

    _nginx_http2_on
    # nginx kept the site password from the apps after these were written (nginx_base_conf, _download_listing_conf):
    # the listings' bare paths answered 401, which made the browser send it to every path of the site
    if [[ -f /etc/nginx/apps/fancyindex.conf ]] && ! grep -qF 'fastcgi_param HTTP_AUTHORIZATION "";' /etc/nginx/apps/fancyindex.conf; then
        sed -i -E 's/^(\s*)include fastcgi_params;/&\n\1fastcgi_param HTTP_AUTHORIZATION "";/' /etc/nginx/apps/fancyindex.conf
    fi
    for listing in $(_download_listings); do
        loc=$(sed -n 's|^location /\([^ ]*\) {$|\1|p' "/etc/nginx/apps/${listing}.conf" 2> /dev/null | head -1)
        [[ -z $loc ]] || nginx_bare_redirect_add "/etc/nginx/apps/${listing}.conf" "$loc"
    done
    # servers installed before the jail
    nginx_f2b_jail_write

    if [[ $(_nginx_conf_sum /etc/php) != "$php_before" ]]; then
        echo_progress_start "Restarting php-fpm"
        restart_php_fpm
        echo_progress_done
    fi
    if [[ $(_nginx_conf_sum /etc/nginx) != "$nginx_before" ]]; then
        if nginx_config_ok; then
            echo_progress_start "Reloading nginx"
            systemctl reload nginx
            echo_progress_done
        else
            echo_warn "nginx refused its config (above) and was not reloaded: fix it, then run systemctl reload nginx"
        fi
    fi
}

if [[ -f /install/.nginx.lock ]]; then update_nginx; fi

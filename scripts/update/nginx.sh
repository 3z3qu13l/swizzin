#!/bin/bash

# nginx 1.25.1+ deprecates "listen ... ssl http2" for "http2 on;": the sites get the new form, once per server block.
# Changes nothing when nginx -t already fails, and puts every site back when nginx -t rejects the result
function _nginx_http2_on() {
    local h2confs f i orig bak copied=1 restored=1
    #shellcheck source=sources/functions/nginx
    . /etc/swizzin/sources/functions/nginx
    readarray -t h2confs < <(grep -lsE '^\s*listen\s.*\sssl\s+http2\b' /etc/nginx/sites-enabled/*)
    ((${#h2confs[@]})) && nginx_http2_directive || return 0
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
    local php_before nginx_before
    php_before=$(_nginx_conf_sum /etc/php)
    nginx_before=$(_nginx_conf_sum /etc/nginx)
    # Install missing nginx packages
    LIST="php-fpm php-cli php-dev php-xml php-curl php-xmlrpc php-json php-mbstring php-xml php-zip"
    apt_install $LIST
    # Include php functions and set vars
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    phpversion=$(php_service_version)
    # php-opcache is a virtual package on Debian 13, which apt_install always takes for missing: its versioned one is checked.
    # PHP 8.5 (resolute) builds opcache in, there is no php-opcache package any more
    if [[ $(lsb_release -cs) != resolute ]] && ! check_installed "php${phpversion}-opcache"; then
        apt_install php-opcache
    fi
    cd /etc/php
    phpv=$(ls -d */ | cut -d/ -f1)
    # Reconfigure php.ini for php-fpm, enable opcache php module, set environment PATH var for php
    local php_ini_edits=(-e "s/post_max_size = 8M/post_max_size = 64M/"
        -e "s/upload_max_filesize = 2M/upload_max_filesize = 92M/"
        -e "s/expose_php = On/expose_php = Off/"
        -e "s/128M/768M/"
        -e "s/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/"
        -e "s/;opcache.enable=0/opcache.enable=1/"
        -e "s/;opcache.memory_consumption=64/opcache.memory_consumption=128/"
        -e "s/;opcache.max_accelerated_files=2000/opcache.max_accelerated_files=4000/"
        -e "s/;opcache.revalidate_freq=2/opcache.revalidate_freq=240/")
    for version in $phpv; do
        if [[ -f /etc/php/$version/fpm/php.ini ]]; then
            if ! sed "${php_ini_edits[@]}" /etc/php/$version/fpm/php.ini | cmp -s - /etc/php/$version/fpm/php.ini ||
                grep -qs ';env\[PATH\]' /etc/php/$version/fpm/pool.d/www.conf; then
                echo_progress_start "Updating config for PHP $version"
                sed -i "${php_ini_edits[@]}" /etc/php/$version/fpm/php.ini
                sed -i 's/;env\[PATH\]/env[PATH]/g' /etc/php/$version/fpm/pool.d/www.conf
                echo_progress_done
            fi
            [[ -f /etc/php/$version/mods-available/opcache.ini ]] && phpenmod -v $version opcache
        fi
    done

    if [[ ! -f /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf ]]; then
        echo_progress_start "Enabling fancyindex module"
        mkdir -p /etc/nginx/modules-enabled/
        ln -s /usr/share/nginx/modules-available/mod-http-fancyindex.conf /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf
        echo_progress_done
    fi

    fcgis=($(find /etc/nginx -type f -exec grep -l "fastcgi_pass unix:/run/php/" {} \;))
    err=()
    for f in ${fcgis[@]}; do
        err+=($(grep -L "fastcgi_pass unix:/run/php/php${phpversion}-fpm.sock" $f))
    done
    for fix in ${err[@]}; do
        echo_progress_start "Updating PHP${phpversion} to use socket"
        sed -i "s/fastcgi_pass .*/fastcgi_pass unix:\/run\/php\/php${phpversion}-fpm.sock;/g" $fix
        echo_progress_done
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

    if [[ -f /install/.rutorrent.lock ]]; then
        if grep -q "Content-Security-Policy" /etc/nginx/apps/rindex.conf; then
            :
        else
            echo_progress_start "Updating rutorrent nginx config"
            cat > /etc/nginx/apps/rindex.conf << EOR
location /rtorrent.downloads {
  alias /home/\$remote_user/torrents/rtorrent;
  disable_symlinks if_not_owner from=/home/\$remote_user;
  include /etc/nginx/snippets/fancyindex.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;

  location ~* \.php($|/) {

  }
  # Files that a browser opens as a document able to run scripts (HTML, XML, SVG...,
  # following nginx's mime.types) are sandboxed: their scripts cannot act as the
  # dashboard. An add_header here replaces the server's, so those are repeated.
  location ~* \.(s?html?|xhtml|xml|svgz?|atom|rss|mml|kml|xspf)\$ {
    add_header Content-Security-Policy "sandbox" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
  }
}
EOR
            echo_progress_done
        fi
    fi

    if [[ -f /install/.deluge.lock ]]; then
        if grep -q "Content-Security-Policy" /etc/nginx/apps/dindex.conf; then
            :
        else
            echo_progress_start "Updating deluge nginx config"
            cat > /etc/nginx/apps/dindex.conf << DIN
location /deluge.downloads {
  alias /home/\$remote_user/torrents/deluge;
  disable_symlinks if_not_owner from=/home/\$remote_user;
  include /etc/nginx/snippets/fancyindex.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;

  location ~* \.php$ {

  }
  # Files that a browser opens as a document able to run scripts (HTML, XML, SVG...,
  # following nginx's mime.types) are sandboxed: their scripts cannot act as the
  # dashboard. An add_header here replaces the server's, so those are repeated.
  location ~* \.(s?html?|xhtml|xml|svgz?|atom|rss|mml|kml|xspf)\$ {
    add_header Content-Security-Policy "sandbox" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
  }
}
DIN
            echo_progress_done
        fi
    fi

    if [[ -f /install/.transmission.lock ]]; then
        # The 2022 update wrote a folder Transmission does not use, unless an admin chose it at install
        # shellcheck disable=SC2016 # $remote_user is nginx's
        if grep -qE '^\s*alias /home/\$remote_user/torrents/transmission/?;' /etc/nginx/apps/tmsindex.conf &&
            ! compgen -G '/home/*/torrents/transmission' > /dev/null; then
            echo_progress_start "Pointing the transmission downloads listing to transmission/downloads"
            sed -i -E 's|^(\s*alias /home/\$remote_user/)torrents/transmission/?;|\1transmission/downloads;|' /etc/nginx/apps/tmsindex.conf
            for u in $(_get_user_list); do
                _www_acl_served "$u" transmission/downloads >> "$log" 2>&1 || echo_warn "Could not let nginx read /home/$u/transmission/downloads"
            done
            echo_progress_done
        fi
        if grep -q "Content-Security-Policy" /etc/nginx/apps/tmsindex.conf; then
            :
        else
            echo_progress_start "Updating transmission nginx config"
            cat > /etc/nginx/apps/tmsindex.conf << DIN
location /transmission.downloads {
  alias /home/\$remote_user/transmission/downloads;
  disable_symlinks if_not_owner from=/home/\$remote_user;
  include /etc/nginx/snippets/fancyindex.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;

  location ~* \.php$ {

  }
  # Files that a browser opens as a document able to run scripts (HTML, XML, SVG...,
  # following nginx's mime.types) are sandboxed: their scripts cannot act as the
  # dashboard. An add_header here replaces the server's, so those are repeated.
  location ~* \.(s?html?|xhtml|xml|svgz?|atom|rss|mml|kml|xspf)\$ {
    add_header Content-Security-Policy "sandbox" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
  }
}
DIN
            echo_progress_done
        fi
    fi

    if [[ -f /install/.qbittorrent.lock ]]; then
        if grep -q "Content-Security-Policy" /etc/nginx/apps/qbtindex.conf; then
            :
        else
            echo_progress_start "Updating qbittorrent nginx config"
            cat > /etc/nginx/apps/qbtindex.conf << DIN
location /qbittorrent.downloads {
  alias /home/\$remote_user/torrents/qbittorrent;
  disable_symlinks if_not_owner from=/home/\$remote_user;
  include /etc/nginx/snippets/fancyindex.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;

  location ~* \.php\$ {

  }
  # Files that a browser opens as a document able to run scripts (HTML, XML, SVG...,
  # following nginx's mime.types) are sandboxed: their scripts cannot act as the
  # dashboard. An add_header here replaces the server's, so those are repeated.
  location ~* \.(s?html?|xhtml|xml|svgz?|atom|rss|mml|kml|xspf)\$ {
    add_header Content-Security-Policy "sandbox" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
  }
}
DIN
            echo_progress_done
        fi
    fi

    # Sync body size in proxy.conf with server value.
    if grep -q 'client_max_body_size 10M;' /etc/nginx/snippets/proxy.conf; then
        echo_progress_start "Setting client_max_body_size default to 40MB"
        sed -i 's|client_max_body_size 10M;|client_max_body_size 40M;|g' /etc/nginx/snippets/proxy.conf
        echo_progress_done
    fi

    # Only the cipher suites still considered safe, and the key exchange nginx picks (X25519, post-quantum where OpenSSL has it)
    if grep -q '^ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512:ECDHE-RSA-AES256-GCM-SHA384:DHE-RSA-AES256-GCM-SHA384:EECDH+AESGCM:EDH+AESGCM;$' /etc/nginx/snippets/ssl-params.conf; then
        echo_progress_start "Upgrading SSL ciphers"
        sed -e 's|^ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512:ECDHE-RSA-AES256-GCM-SHA384:DHE-RSA-AES256-GCM-SHA384:EECDH+AESGCM:EDH+AESGCM;$|ssl_ciphers ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305;|' \
            -e 's|^ssl_ecdh_curve secp384r1;$|ssl_ecdh_curve auto;|' -i /etc/nginx/snippets/ssl-params.conf
        echo_progress_done
    fi

    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    nginx_gzip_conf

    # The /<user> XMLRPC location let nginx, hence every PHP app (both are www-data), drive each rTorrent,
    # which runs any command it is sent. Clients outside swizzin go through ruTorrent, which refuses those
    if compgen -G '/etc/nginx/apps/*.scgi.conf' > /dev/null; then
        echo_progress_start "Removing the /<user> rTorrent XMLRPC locations"
        used=()
        for f in /etc/nginx/apps/*.scgi.conf; do
            u=$(basename "$f" .scgi.conf)
            if grep -qsE "\"POST /${u}[/? ]" /var/log/nginx/access.log /var/log/nginx/access.log.1; then used+=("$u"); fi
            rm -f "$f"
        done
        echo_progress_done
        if ((${#used[@]})); then
            echo_warn "An rTorrent client used https://<this server>/<user> lately (${used[*]}), which is gone: point it to https://<this server>/rutorrent/plugins/httprpc/action.php with the same login"
        fi
    fi

    # box remove used to leave these download listings answering
    [[ -f /install/.qbittorrent.lock ]] || rm -f /etc/nginx/apps/qbtindex.conf
    [[ -f /install/.transmission.lock ]] || rm -f /etc/nginx/apps/tmsindex.conf

    _nginx_http2_on

    #shellcheck source=sources/functions/nginx
    . /etc/swizzin/sources/functions/nginx
    # nginx no longer knows http2_push_preload, which the jfa-go and qBittorrent confs set: nginx -t warned
    grep -l 'http2_push_preload' /etc/nginx/apps/*.conf 2> /dev/null | xargs -r sed -i '/http2_push_preload/d'

    if [[ ! -f $nginx_restart_dropin ]]; then
        echo_progress_start "Letting systemd restart nginx after a crash"
        nginx_unit_restart
        echo_progress_done
    fi

    # the apps on a port of their own keep it across box remove nginx, which deletes their site file
    local app p
    for app in dispatcharr listenarr seerr superstation uptimekuma; do
        p=$(grep -oP 'listen \K[0-9]+' "/etc/nginx/sites-enabled/$app" 2> /dev/null | head -1)
        [[ -n $p ]] && ! swizdb get "$app/nginx-port" > /dev/null 2>&1 && swizdb set "$app/nginx-port" "$p"
    done

    if [[ $(_nginx_conf_sum /etc/php) != "$php_before" ]]; then
        echo_progress_start "Restarting php-fpm"
        restart_php_fpm
        echo_progress_done
    fi
    if [[ $(_nginx_conf_sum /etc/nginx) != "$nginx_before" ]]; then
        echo_progress_start "Reloading nginx"
        systemctl reload nginx
        echo_progress_done
    fi
}

if [[ -f /install/.nginx.lock ]]; then update_nginx; fi

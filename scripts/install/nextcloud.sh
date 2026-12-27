#!/bin/bash
#
# [Install nextcloud package]
#
# Author:   liara for QuickBox.io
# Ported to swizzin by liara
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
# settings-kept: box remove keeps nothing of Nextcloud, and this install stops when it finds its files or its database

# _nextcloud_quote <text>: prints the text escaped for a '...' string, in MariaDB SQL as in PHP: only \ and ' are
# special there. The caller writes the quotes around it
_nextcloud_quote() {
    local text=${1//\\/\\\\}
    printf '%s' "${text//\'/\\\'}"
}

# _nextcloud_no_answer <variable>: stops the install when a question finds no input left, which would ask it forever
_nextcloud_no_answer() {
    echo
    echo_error "No answer to read: set $1"
    exit 1
}

# _nextcloud_mysql_errors: copies to the log only the error codes of the mysql messages on stdin: an error can quote its
# statement, a password with it
_nextcloud_mysql_errors() {
    # shellcheck disable=SC2154 # log is exported by globals.sh
    grep -o '^ERROR [0-9]* ([0-9A-Z]*)' >> "$log"
}

# _nextcloud_mysql [<mysql option>...]: runs mysql as root on the SQL of stdin, root's password ($password) in the
# environment, which only root can read, unlike the command line. Errors as _nextcloud_mysql_errors
_nextcloud_mysql() {
    MYSQL_PWD=$password mysql --user=root "$@" 2> >(_nextcloud_mysql_errors)
}

# _nextcloud_db_found: prints how many of the nextcloud database and its user nextcloud@localhost exist (0 to 2).
# Fails when root cannot log in
_nextcloud_db_found() {
    _nextcloud_mysql --batch --skip-column-names <<< "SELECT (SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = 'nextcloud') + (SELECT COUNT(*) FROM mysql.user WHERE User = 'nextcloud' AND Host = 'localhost');"
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

ip=$(server_ip)
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Web server not detected. Install nginx, then install Nextcloud again."
    exit 1
else
    master=$(_get_master_username)
    masterpass=$(_get_user_password "$master")
    if [[ -z $masterpass ]]; then
        echo_error "No password found for ${master}: Nextcloud would have no admin"
        exit 1
    fi
    nextpass=$NEXTCLOUD_DB_PASSWORD
    while [[ -z $nextpass ]]; do
        echo_query "Please choose a password for the nextcloud mysql user." "hidden"
        IFS= read -rs 'nextpass' || _nextcloud_no_answer NEXTCLOUD_DB_PASSWORD
        echo
    done
    # the server, not the client: mysql alone may come without a server to log in to
    if [[ -x /usr/sbin/mysqld || -x /usr/sbin/mariadbd ]]; then
        echo_warn "Existing mysql server detected!"
        # set, even empty (root logs in through the socket), it answers the question
        if [[ -v NEXTCLOUD_MYSQL_ROOT_PASSWORD ]]; then
            password=$NEXTCLOUD_MYSQL_ROOT_PASSWORD
        else
            echo_query "Please enter mysql root password so that installation may continue." "hidden"
            IFS= read -rs 'password'
            echo
        fi
    else
        password=$NEXTCLOUD_MYSQL_ROOT_PASSWORD
        while [[ -z $password ]]; do
            echo_query "Please enter a mysql root password" "hidden"
            IFS= read -rs 'pass1' || _nextcloud_no_answer NEXTCLOUD_MYSQL_ROOT_PASSWORD
            echo_query "Re-enter password to verify" "hidden"
            IFS= read -rs 'pass2' || _nextcloud_no_answer NEXTCLOUD_MYSQL_ROOT_PASSWORD
            if [[ $pass1 == "$pass2" ]]; then
                password=$pass1
            else
                echo_warn "Passwords do not match"
            fi
        done
        echo_progress_start "Installing database"
        apt_install mariadb-server
        if [[ $(systemctl is-active mysql) != "active" ]]; then
            systemctl start mysql
        fi
        # on stdin, out of the process list; SET PASSWORD keeps root's login through the socket
        mysql --user=root <<< "SET PASSWORD FOR root@localhost = PASSWORD('$(_nextcloud_quote "$password")');" 2> >(_nextcloud_mysql_errors)
        echo_progress_done "Database installed"
    fi
    found=$(_nextcloud_db_found) || {
        echo_error "Could not log in to the database as root (wrong mysql root password?), see $log"
        exit 1
    }
    if [[ $found != 0 ]]; then
        echo_error "The database already has a nextcloud database or user (left by an earlier install?): drop them (DROP DATABASE nextcloud; DROP USER nextcloud@localhost;), then install Nextcloud again"
        exit 1
    fi
    # before its nginx config is touched: without it, the default site would serve these files
    if [[ -e /srv/nextcloud ]]; then
        echo_error "/srv/nextcloud is already there (left by an earlier install?): move it out of /srv, then install Nextcloud again"
        exit 1
    fi
    #Depends
    apt_install unzip php-mysql php-common php-gd php-curl php-zip php-xml php-mbstring php-redis
    #shellcheck source=sources/functions/redis
    . /etc/swizzin/sources/functions/redis
    redis_install
    #a2enmod rewrite > /dev/null 2>&1
    # private to root: in /tmp a local user could create the nextcloud folder or zip first and swap the code
    nc_tmp=$(mktemp -d) || exit 1
    tmp_cleanup_add "$nc_tmp"
    cd "$nc_tmp" || exit 1

    echo_progress_start "Configuring nginx and php"
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    php_app_pool nextcloud Nextcloud 30 || exit 1

    # Until the setup is done, only the install's own request reaches Nextcloud: from this server, with this token.
    # The file stays readable by root only while it holds the token: any local account could send it from 127.0.0.1
    setup_token=$(tr -dc A-Za-z0-9 < /dev/urandom 2> /dev/null | head -c 32)
    rm -f /etc/nginx/apps/nextcloud.conf
    (umask 077 && cat > /etc/nginx/apps/nextcloud.conf) << EOF
# The following 2 rules are only needed for the user_webfinger app.
# Uncomment it if you're planning to use this app.
#rewrite ^/.well-known/host-meta /nextcloud/public.php?service=host-meta last;
#rewrite ^/.well-known/host-meta.json /nextcloud/public.php?service=host-meta-json last;

# The following rule is only needed for the Social app.
# Uncomment it if you're planning to use this app.
#rewrite ^/.well-known/webfinger /nextcloud/public.php?service=webfinger last;

# server level: the PHP locations nested in /nextcloud skip its if # swizzin: until the setup is done
set \$swizzin_nextcloud_setup "\$uri:\$http_x_swizzin_setup"; # swizzin: until the setup is done
if (\$swizzin_nextcloud_setup ~ "^/nextcloud[^:]*:(?!${setup_token}\$)") { return 403; } # swizzin: until the setup is done

location = /.well-known/carddav {
  return 301 \$scheme://\$host:\$server_port/nextcloud/remote.php/dav;
}
location = /.well-known/caldav {
  return 301 \$scheme://\$host:\$server_port/nextcloud/remote.php/dav;
}

location /.well-known/acme-challenge { }

location ^~ /nextcloud {
    allow 127.0.0.1; allow ::1; deny all; # swizzin: until the setup is done

    # set max upload size
    client_max_body_size 512M;
    fastcgi_buffers 64 4K;

    # Enable gzip but do not remove ETag headers
    gzip on;
    gzip_vary on;
    gzip_comp_level 4;
    gzip_min_length 256;
    gzip_proxied expired no-cache no-store private no_last_modified no_etag auth;
    gzip_types application/atom+xml text/javascript application/javascript application/json application/ld+json application/manifest+json application/rss+xml application/vnd.geo+json application/vnd.ms-fontobject application/wasm application/x-font-ttf application/x-web-app-manifest+json application/xhtml+xml application/xml font/opentype image/bmp image/svg+xml image/x-icon text/cache-manifest text/css text/plain text/vcard text/vnd.rim.location.xloc text/vtt text/x-component text/x-cross-domain-policy;

    # Uncomment if your server is build with the ngx_pagespeed module
    # This module is currently not supported.
    #pagespeed off;

    # the JavaScript modules: nginx's mime.types may not know .mjs, and a browser refuses a module of another type
    include mime.types;
    types {
        text/javascript mjs;
    }

    location /nextcloud {
        rewrite ^ /nextcloud/index.php;
    }

    location ~ ^\/nextcloud\/(?:build|tests|config|lib|3rdparty|templates|data)(?:\$|\/) {
        deny all;
    }
    location ~ ^\/nextcloud\/(?:\.|autotest|occ|issue|indie|db_|console) {
        deny all;
    }

    location ~ ^\/nextcloud\/(?:index|remote|public|cron|core\/ajax\/update|status|ocs\/v[12]|updater\/.+|oc[ms]-provider\/.+)\.php(?:\$|\/) {
        fastcgi_split_path_info ^(.+?\.php)(\/.*|)\$;
        set \$path_info \$fastcgi_path_info;
        try_files \$fastcgi_script_name =404;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_param PATH_INFO \$path_info;
        fastcgi_param HTTPS on;
        # Avoid sending the security headers twice
        fastcgi_param modHeadersAvailable true;
        # Enable pretty urls
        fastcgi_param front_controller_active true;
        fastcgi_pass unix:/run/php-fpm-nextcloud.sock;
        fastcgi_intercept_errors on;
        fastcgi_request_buffering off;
        # the setup the install runs takes longer than nginx's default 60 s
        fastcgi_read_timeout 600s;
    }

    location ~ ^\/nextcloud\/(?:updater|oc[ms]-provider)(?:\$|\/) {
        try_files \$uri/ =404;
        index index.php;
    }

    # Adding the cache control header for js, css and map files
    # Make sure it is BELOW the PHP block
    location ~ ^\/nextcloud\/.+[^\/]\.(?:css|js|mjs|svg|gif|ico|jpg|png|webp|wasm|tflite|map|ogg|flac|mp4|webm)\$ {
        try_files \$uri /nextcloud/index.php\$request_uri;
        add_header Cache-Control "public, max-age=15778463";
        # the security headers again: an add_header here drops the ones of the levels above
        add_header Referrer-Policy "no-referrer" always;
        add_header X-Content-Type-Options "nosniff" always;
        add_header X-Frame-Options "SAMEORIGIN" always;
        add_header X-Permitted-Cross-Domain-Policies "none" always;
        add_header X-Robots-Tag "noindex, nofollow" always;
        access_log off;
    }

    location ~ ^\/nextcloud\/.+[^\/]\.(?:otf|woff2?)\$ {
        try_files \$uri /nextcloud/index.php\$request_uri;
        expires 7d;
        access_log off;
    }

    # served as files too: /nextcloud sends everything else to index.php
    location ~ ^\/nextcloud\/.+[^\/]\.(?:html|ttf|jpeg|bcmap)\$ {
        try_files \$uri /nextcloud/index.php\$request_uri;
        access_log off;
    }
}
EOF
    # before the files are in /srv, which the default site serves: autoconfig.php must never be served as a plain file,
    # nor index.php before the setup, and the setup request needs PHP
    if ! nginx_config_ok || ! systemctl reload nginx; then
        rm -f /etc/nginx/apps/nextcloud.conf
        echo_error "nginx did not take Nextcloud's config (above): fix it, then install Nextcloud again"
        exit 1
    fi
    echo_progress_done

    echo_progress_start "Downloading and extracting Nextcloud"
    zip=latest.zip
    # Nextcloud 35 needs PHP 8.3, bookworm has 8.2: drop this with bookworm
    [[ $(_os_codename) == bookworm ]] && zip='latest-34.zip'
    nc_url="https://download.nextcloud.com/server/releases/$zip"
    if ! wget --timeout=30 --tries=3 "$nc_url" >> "${log}" 2>&1 || ! release_sum_ok "$zip" "$nc_url" "${zip}.sha256" ||
        ! unzip "$zip" >> "${log}" 2>&1 || ! mv -T nextcloud /srv/nextcloud; then
        rm -f /etc/nginx/apps/nextcloud.conf
        systemctl reload nginx
        echo_error "Could not download, check (sha256), extract or move Nextcloud to /srv/nextcloud, see $log"
        exit 1
    fi
    cd /tmp || exit 1
    rm -rf "$nc_tmp"
    echo_progress_done "Nextcloud extracted"

    #Set permissions as per nextcloud
    echo_progress_start "Configuring permissions"
    ocpath='/srv/nextcloud'
    htuser=swizzin-nextcloud
    # Nextcloud's, code included: it updates itself from its administration page, which refuses to start when it cannot write
    # one of its files. nginx reads what it serves, but not its files nor its passwords
    mkdir -p "$ocpath"/{data,updater}
    chown -R "${htuser}:${htuser}" "$ocpath"
    chmod 700 "$ocpath"/{config,data}
    chmod +x "${ocpath}/occ"
    echo_progress_done "Permissions set"

    echo_progress_start "Configuring database"
    db_failed=''
    _nextcloud_mysql > /dev/null << SQL || db_failed=1
CREATE DATABASE nextcloud;
CREATE USER nextcloud@localhost IDENTIFIED BY '$(_nextcloud_quote "$nextpass")';
GRANT ALL PRIVILEGES ON nextcloud.* TO nextcloud@localhost;
FLUSH PRIVILEGES;
SQL
    [[ $(_nextcloud_db_found) == 2 ]] || db_failed=1
    if [[ -n $db_failed ]]; then
        # so that box remove nextcloud can take away the files and what the database got
        touch /install/.nextcloud.lock
        echo_error "The Nextcloud database or its user could not be created, see $log. Run box remove nextcloud, then install it again"
        exit 1
    fi
    echo_progress_done "Database configured"

    # The setup page made admin whoever opened it first. With every answer in autoconfig.php, Nextcloud sets itself up on
    # the install's own request, the master as its admin, and deletes the file. The trusted domains are given: Nextcloud
    # would otherwise trust only the host of that request
    echo_progress_start "Setting up Nextcloud"
    domains="'localhost', '$(_nextcloud_quote "$ip")'"
    # read -ra splits the names without expanding a * in them (server_name *.example.com)
    mapfile -t name_lines < <(grep -hoP '^\s*server_name\s+\K[^;]+' /etc/nginx/sites-enabled/default)
    for line in "${name_lines[@]}"; do
        read -ra names <<< "$line"
        for name in "${names[@]}"; do
            [[ $name == _ ]] || domains+=", '$(_nextcloud_quote "$name")'"
        done
    done
    # it holds the master and database passwords: gone whatever happens, a cut session included
    tmp_cleanup_add "${ocpath}/config/autoconfig.php"
    (umask 027 && runuser -u "$htuser" -- tee "${ocpath}/config/autoconfig.php" > /dev/null) << EOF
<?php
\$AUTOCONFIG = [
  'dbtype' => 'mysql',
  'dbname' => 'nextcloud',
  'dbuser' => 'nextcloud',
  'dbpass' => '$(_nextcloud_quote "$nextpass")',
  'dbhost' => 'localhost',
  'dbtableprefix' => 'oc_',
  'directory' => '${ocpath}/data',
  'adminlogin' => '$(_nextcloud_quote "$master")',
  'adminpass' => '$(_nextcloud_quote "$masterpass")',
  'trusted_domains' => [${domains}],
];
EOF
    # a failed setup page shows the autoconfig answers, passwords included: only this request reaches it
    # the token on stdin, out of the process list
    printf 'X-Swizzin-Setup: %s\n' "$setup_token" |
        curl -sk --max-time 600 -H @- -H "Host: ${ip}" https://127.0.0.1/nextcloud/index.php -o /dev/null >> "$log" 2>&1
    # PHP may still be at it when curl gives up
    for _ in {1..36}; do
        [[ ! -f ${ocpath}/config/autoconfig.php ]] && grep -q "'installed' => true" "${ocpath}/config/config.php" 2> /dev/null && break
        sleep 5
    done
    rm -f "${ocpath}/config/autoconfig.php"
    if ! grep -q "'installed' => true" "${ocpath}/config/config.php" 2> /dev/null; then
        # so that box remove nextcloud can take away the files, the database and its user
        touch /install/.nextcloud.lock
        echo_error "Nextcloud could not set itself up (see ${ocpath}/data/nextcloud.log): it stays closed to the network. Run box remove nextcloud, then install it again"
        exit 1
    fi
    sed -i '/# swizzin: until the setup is done$/d' /etc/nginx/apps/nextcloud.conf
    chmod 644 /etc/nginx/apps/nextcloud.conf
    systemctl reload nginx
    echo_progress_done "Nextcloud set up"

    # its jobs (trash, versions, notifications) otherwise wait for someone to open a page. cron.php tells Nextcloud, at its
    # first run, that the system runs them
    cat > /etc/systemd/system/swizzin-nextcloud-cron.service << EOF
[Unit]
Description=Nextcloud background jobs
After=mariadb.service

[Service]
# keys-visible: runs as Nextcloud's own account, which no home is open to
Type=oneshot
User=${htuser}
Group=${htuser}
$(unit_sandbox full)
ExecStart=/usr/bin/php -f ${ocpath}/cron.php
EOF
    cat > /etc/systemd/system/swizzin-nextcloud-cron.timer << EOF
[Unit]
Description=Nextcloud background jobs every 5 minutes

[Timer]
OnCalendar=*:0/5

[Install]
WantedBy=timers.target
EOF
    systemctl daemon-reload
    systemctl enable -q --now swizzin-nextcloud-cron.timer >> "$log" 2>&1 ||
        echo_warn "Nextcloud's background jobs only run when someone opens a page: their timer did not start (journalctl -u swizzin-nextcloud-cron.timer)"

    # its cache, which it otherwise reads again from the database and the disk at each request. A Redis of its own: APCu, in
    # PHP's memory, is open to every PHP app of the server
    cat > /etc/systemd/system/swizzin-nextcloud-redis.service << EOF
[Unit]
Description=Nextcloud's cache (Redis)

[Service]
# keys-visible: runs as Nextcloud's own account, which no home is open to
Type=notify
User=${htuser}
Group=${htuser}
RuntimeDirectory=swizzin-nextcloud-redis
RuntimeDirectoryMode=0700
ExecStart=/usr/bin/redis-server --port 0 --unixsocket /run/swizzin-nextcloud-redis/redis.sock --unixsocketperm 700 --save "" --appendonly no --maxmemory 128mb --maxmemory-policy allkeys-lru --supervised systemd --dir /run/swizzin-nextcloud-redis
Restart=always
RestartSec=5
$(unit_sandbox /run/swizzin-nextcloud-redis)

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    if ! systemctl enable -q --now swizzin-nextcloud-redis >> "$log" 2>&1 || ! (cd / && runuser -u "$htuser" -- php "${ocpath}/occ" config:import) >> "$log" 2>&1 << 'EOF'; then
{"system": {"memcache.local": "\\OC\\Memcache\\Redis", "redis": {"host": "/run/swizzin-nextcloud-redis/redis.sock", "port": 0}}}
EOF
        echo_warn "Nextcloud runs without its cache (see $log)"
    fi

    touch /install/.nextcloud.lock
    echo_success "Nextcloud installed"

    echo_info "Nextcloud is on https://${ip}/nextcloud: log in as ${master}, with your password"
    echo_info "It answers only on localhost, ${ip} and the site's server names: behind NAT, add your public address with sudo -u ${htuser} php ${ocpath}/occ config:system:set trusted_domains 5 --value=<host>"
fi

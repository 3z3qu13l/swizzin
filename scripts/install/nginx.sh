#!/bin/bash
# nginx installer
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

codename=$(_os_codename)

if [[ -n $(pidof apache2) ]]; then
    if [[ -z $apache2 ]]; then
        if (whiptail --title "apache2 conflict" --yesno --yes-button "Purge it!" --no-button "Disable it" "WARNING: The installer has detected that apache2 is already installed. To continue, the installer must either purge apache2 or disable it." 8 78); then
            apache2=purge
        else
            apache2=disable
        fi
    fi
    if [[ $apache2 == "purge" ]]; then
        echo_progress_start "Purging apache2"
        systemctl disable apache2 >> /dev/null 2>&1
        systemctl stop apache2
        apt_remove --purge apache2
        echo_progress_done "Apache purged"
    elif [[ $apache2 == "disable" ]]; then
        echo_progress_start "Disabling apache2"
        systemctl disable apache2 >> /dev/null 2>&1
        systemctl stop apache2
        echo_progress_done "Apache disabled"
    fi
fi

case $codename in
    resolute)
        # PHP 8.5 builds opcache in, there is no php-opcache package any more
        opcache=
        ;;
    *)
        opcache="php-opcache"
        ;;
esac

# Prepare the /etc/nginx/ssl/ for openssl dhparm generation
mkdir -p /etc/nginx/ssl/
chmod 700 /etc/nginx/ssl
cd /etc/nginx/ssl || exit 1

# Create temp.log for openssl dhparm generation to prevent a race condition with logging
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
templog="/root/logs/temp.log"
rm_if_exists $templog
touch $templog

# Start openssl dhparam as a background task using temp.log
openssl dhparam -out dhparam.pem 2048 >> $templog 2>&1 &

# Install packages for nginx in the foreground
APT="nginx libnginx-mod-http-fancyindex ssl-cert php-fpm libfcgi0ldbl php-cli php-dev php-xml php-curl php-xmlrpc php-json php-mbstring ${opcache} php-zip"
apt_install $APT

# Wait for the background task of openssl dhparm generation to finish
wait

# Append the results of temp.log to swizzin.log and remove temp.log
echo_log_only "Begin of OpenSSL dhparm results"
cat $templog >> $log 2>&1
echo_log_only "End of OpenSSL dhparm results"
rm_if_exists $templog

# Began configuring nginx in the foreground
mkdir -p /srv
cd /etc/php || exit 1
phpv=$(ls -d */ | cut -d/ -f1)
echo_progress_start "Making adjustments to PHP"
for version in $phpv; do
    sed -i -e "s/post_max_size = 8M/post_max_size = 64M/" \
        -e "s/upload_max_filesize = 2M/upload_max_filesize = 92M/" \
        -e "s/expose_php = On/expose_php = Off/" \
        -e "s/128M/768M/" \
        -e "s/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/" \
        -e "s/;opcache.enable=0/opcache.enable=1/" \
        -e "s/;opcache.memory_consumption=64/opcache.memory_consumption=128/" \
        -e "s/;opcache.max_accelerated_files=2000/opcache.max_accelerated_files=4000/" \
        -e "s/;opcache.revalidate_freq=2/opcache.revalidate_freq=240/" /etc/php/$version/fpm/php.ini
    [[ -f /etc/php/$version/mods-available/opcache.ini ]] && phpenmod -v $version opcache
    sed -i 's/;env\[PATH\]/env[PATH]/g' /etc/php/$version/fpm/pool.d/www.conf
done
echo_progress_done "PHP config modified"

if [[ ! -f /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf ]]; then
    mkdir -p /etc/nginx/modules-enabled/
    ln -s /usr/share/nginx/modules-available/mod-http-fancyindex.conf /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf
fi

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
phpversion=$(php_service_version)
sock="php${phpversion}-fpm"
echo_info "Using ${sock} in the nginx config"

rm -rf /etc/nginx/sites-enabled/default

echo_progress_start "Creating default nginx site config and certificates"
nginx_base_conf "$sock"
nginx_gzip_conf
echo_progress_done "Config installed"

echo_progress_start "Installing fancyindex"
#shellcheck source=sources/functions/fancyindex
. /etc/swizzin/sources/functions/fancyindex
download_theme
cat_config

echo_progress_done "Fancyindex installed"

# no script of scripts/nginx writes Nextcloud's config: box remove nginx kept it aside. Before the app loop: an app
# script (ruTorrent) reloads nginx, which would serve /srv/nextcloud as plain files until then
if [[ -f /install/.nextcloud.lock && -f /root/nextcloud.nginx.conf ]]; then
    mv /root/nextcloud.nginx.conf /etc/nginx/apps/nextcloud.conf
    chown root:root /etc/nginx/apps/nextcloud.conf
    echo_info "Nextcloud's nginx config, kept by box remove nginx, is back in /etc/nginx/apps/nextcloud.conf"
elif [[ -f /install/.nextcloud.lock && ! -f /etc/nginx/apps/nextcloud.conf ]]; then
    # served as plain files, its config.php would give away the database password
    echo "location /nextcloud { deny all; }" > /etc/nginx/apps/nextcloud.conf
    echo_warn "Nextcloud's nginx config was not kept: Nextcloud is blocked. Run box remove nextcloud, then box install nextcloud"
fi

locks=($(find /usr/local/bin/swizzin/nginx -type f -printf "%f\n" | cut -d "." -f 1 | sort -d -r))
for i in "${locks[@]}"; do
    app=${i}
    if [[ -f /install/.$app.lock ]]; then
        echo_progress_start "Installing nginx config for $app"
        bash /usr/local/bin/swizzin/nginx/$app.sh
        echo_progress_done "Nginx config for $app installed"
    fi
done

nginx_unit_restart
if nginx_config_ok; then
    echo_progress_start "Restarting nginx"
    systemctl restart nginx
    echo_progress_done "Nginx restarted"
else
    echo_error "nginx refused its config (above) and was not restarted: fix it, then run systemctl restart nginx"
fi

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
restart_php_fpm

echo_success "Nginx installed"
touch /install/.nginx.lock

#!/bin/bash
# A script to reset your nginx configs to the latest versions "upgrading" nginx
# Beware, this script *will* overwrite any personal modifications you have made.
# Author: liara

hostname=$(grep -m1 "server_name" /etc/nginx/sites-enabled/default | awk '{print $2}' | sed 's/;//g')
locks=($(find /usr/local/bin/swizzin/nginx -type f -printf "%f\n" | cut -d "." -f 1 | sort -d -r))

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

for i in "${locks[@]}"; do
    app=${i}
    if [[ -f /install/.$app.lock ]]; then
        # the per-user upstreams in conf.d too: the app's script writes them again. Other files there stay
        rm -f /etc/nginx/apps/$app.conf /etc/nginx/conf.d/*."$app".conf
    fi
done

# the client scripts write their downloads listing again only when it is missing
for listing in $(_download_listings); do
    rm -f "/etc/nginx/apps/${listing}.conf"
done

rm -f /etc/nginx/sites-enabled/default
rm -f /etc/nginx/snippets/{ssl-params,proxy,fancyindex}.conf

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
# the default site copied from install/nginx.sh below writes its listen lines with it
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

phpversion=$(php_service_version)
sock="php${phpversion}-fpm"

if [[ ! -f /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf ]]; then
    ln -s /usr/share/nginx/modules-available/mod-http-fancyindex.conf /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf
fi

for i in NGC SSC PROX FIAC; do
    cmd=$(sed -n -e '/'$i'/,/'$i'/ p' /etc/swizzin/scripts/install/nginx.sh)
    eval "$cmd"
done

#shellcheck source=sources/functions/fancyindex
. /etc/swizzin/sources/functions/fancyindex
# the snippet points to the theme: install it first if box update could not. The snippet is written
# even without it (deleted above, the download locations include it)
[[ -f /srv/fancyindex/flat-theme/header.html ]] || download_theme
cat_config

if [[ ! $hostname == "_" ]]; then
    sed -i "s/server_name _;/server_name $hostname;/g" /etc/nginx/sites-enabled/default
    # a failed Let's Encrypt request leaves the domain without certificate: keep the snakeoil one
    if le_cert_ready "$hostname"; then
        sed -i "s/ssl_certificate .*/ssl_certificate \/etc\/nginx\/ssl\/${hostname}\/fullchain.pem;/g" /etc/nginx/sites-enabled/default
        sed -i "s/ssl_certificate_key .*/ssl_certificate_key \/etc\/nginx\/ssl\/${hostname}\/key.pem;/g" /etc/nginx/sites-enabled/default
    fi
fi

for i in "${locks[@]}"; do
    app=${i}
    if [[ -f /install/.$app.lock ]]; then
        echo_progress_start "Reinstalling nginx config for $app"
        /usr/local/bin/swizzin/nginx/$app.sh
        echo_progress_done
    fi
done
# an earlier upgrade deleted it with the rest of conf.d; checked once every app's config is back
nginx_gzip_conf

# the package upgrade restarts nginx: check the config first
nginx -t > /dev/null 2>&1 || {
    nginx -t
    echo_error "The nginx config is invalid, nginx was not reloaded and will not start again until it is fixed"
    exit 1
}
apt_install --only-upgrade nginx

systemctl reload nginx
echo_success "nginx upgraded, its configs written again"

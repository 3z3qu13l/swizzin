#!/bin/bash
# A script to reset your nginx configs to the latest versions "upgrading" nginx
# Beware, this script *will* overwrite any personal modifications you have made.
# Author: liara
# no-rollback: nginx is the distribution's package, and each config is checked, the former one put back when nginx refuses it

mapfile -t locks < <(find /etc/swizzin/scripts/nginx -type f -printf "%f\n" | cut -d "." -f 1 | sort -d -r)

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

hostname=$(nginx_main_host)

phpversion=$(php_service_version)
sock="php${phpversion}-fpm"

if [[ ! -f /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf ]]; then
    ln -s /usr/share/nginx/modules-available/mod-http-fancyindex.conf /etc/nginx/modules-enabled/50-mod-http-fancyindex.conf
fi

#shellcheck source=sources/functions/fancyindex
. /etc/swizzin/sources/functions/fancyindex
# the snippet points to the theme: install it first if box update could not. The snippet is written
# even without it (the download locations include it)
[[ -f /srv/fancyindex/flat-theme/header.html ]] || download_theme

site=/etc/nginx/sites-enabled/default
snippets=(/etc/nginx/snippets/{ssl-params,proxy,proxy-app,fancyindex}.conf)
# _main_site: writes the main site again, with its host name and certificate, and the snippets
function _main_site() {
    local file
    rm -f "$site" "${snippets[@]}"
    nginx_base_conf "$sock"
    cat_config
    if [[ $hostname != _ ]]; then
        sed -i "s/server_name _;/server_name $hostname;/g" "$site" || return 1
        # a failed Let's Encrypt request leaves the domain without certificate: keep the snakeoil one
        if le_cert_ready "$hostname"; then
            sed -i "s/ssl_certificate .*/ssl_certificate \/etc\/nginx\/ssl\/${hostname}\/fullchain.pem;/g" "$site" || return 1
            sed -i "s/ssl_certificate_key .*/ssl_certificate_key \/etc\/nginx\/ssl\/${hostname}\/key.pem;/g" "$site" || return 1
            nginx_hsts_default || return 1
        fi
    fi
    # cut by a full disk: nginx accepts an empty file
    [[ $(tail -n 1 "$site") == "}" ]] || return 1
    for file in "${snippets[@]}"; do [[ -s $file ]] || return 1; done
}
# a lost SSH session or a Ctrl-C would leave the server without its main site
trap '' INT HUP TERM
nginx_edit_confs "the main site" "$site" "${snippets[@]}" /etc/nginx/apps/fancyindex.conf "$nginx_login_zone_conf" -- _main_site || exit 1
trap - INT HUP TERM
# the client scripts write their downloads listing again only when it is missing
for listing in $(_download_listings); do
    rm -f "/etc/nginx/apps/${listing}.conf"
done

# each script rewrites its app's config in place, and puts the previous one back when nginx refuses the new one
# (nginx_app_conf); no script reloads nginx meanwhile
export SWIZZIN_NGINX_BATCH=1
for i in "${locks[@]}"; do
    app=${i}
    if [[ -f /install/.$app.lock ]]; then
        echo_progress_start "Reinstalling nginx config for $app"
        "/etc/swizzin/scripts/nginx/$app.sh"
        echo_progress_done
    fi
done
# an earlier upgrade deleted it with the rest of conf.d; checked once every app's config is back
nginx_gzip_conf
# rewritten with the default site: the certificates checked there would no longer renew
if grep -qsF "Le_Webroot='${le_webroot}'" /root/.acme.sh/*/*.conf; then le_webroot_add; fi

# the package upgrade restarts nginx: check the config first
nginx -t > /dev/null 2>&1 || {
    nginx -t
    echo_error "The nginx config is invalid, nginx was not reloaded and will not start again until it is fixed"
    exit 1
}
apt_install --only-upgrade nginx

systemctl reload nginx
# the rules of the local ports the configs now name, Emby's closed to other machines
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard
# shellcheck disable=SC2119 # its arguments are optional, none needed here
local_guard_update
echo_success "nginx upgraded, its configs written again"

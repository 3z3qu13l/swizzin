#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# Nextcloud stays, out of reach without nginx, and no script of scripts/nginx writes its config: box install nginx puts
# this copy back
if [[ -f /install/.nextcloud.lock && -f /etc/nginx/apps/nextcloud.conf ]]; then
    cp -p /etc/nginx/apps/nextcloud.conf /root/nextcloud.nginx.conf
    echo_warn "Nextcloud cannot be reached without nginx. Its nginx config is kept in /root/nextcloud.nginx.conf, which box install nginx puts back. Or remove Nextcloud"
fi

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
# ZNC keeps its own copy, in znc.pem, but the renewals no longer reach it
if [[ -f /install/.znc.lock ]] && le_cert_ready "$(nginx_main_host)"; then
    echo_warn "ZNC keeps its copy of the Let's Encrypt certificate, no longer renewed: run box install letsencrypt after box install nginx before it expires"
fi
# nginx_hsts: browsers keep to HTTPS for this name long after nginx is gone
hsts_host=
if grep -qsE '^\s*add_header Strict-Transport-Security ' /etc/nginx/sites-enabled/default; then hsts_host=$(nginx_main_host); fi
# apt and this script delete the whole folders, with the sites, certificates and PHP settings the admin added: a copy
# stays, and nothing goes without it. A folder of its own each time: an earlier copy may still be there
nginx_saved=$(mktemp -d "/root/nginx-saved-$(date +%Y%m%d)-XXXXXX") && tmp_cleanup_add "$nginx_saved" || exit 1
for d in /etc/nginx /etc/php; do
    # a second run after one that was cut: what it deleted is in the first copy
    [[ -d $d ]] || continue
    if ! cp -a "$d" "$nginx_saved/" 2>> "$log"; then
        echo_error "Could not copy ${d} to ${nginx_saved} (full disk? see $log): nginx was not removed"
        exit 1
    fi
done
# before apt, which ends this script when it fails: the copy may then be the only one left
if [[ -n $(ls -A "$nginx_saved") ]]; then
    tmp_cleanup_keep "$nginx_saved"
    echo_info "The sites, certificates and PHP settings of the server, yours included, are copied to ${nginx_saved} (delete it if you do not need them)"
fi
# ssl-cert stays: cups and postgresql-common depend on it, vsftpd uses its certificate, and apt would remove
# what depends on it
nginx_dependants=$(apt_dependants nginx libnginx-mod-http-fancyindex | grep -vE '^(nginx|libnginx-mod-|python3-certbot-nginx$)')
[[ -n $nginx_dependants ]] && echo_warn "Removing nginx also removes: ${nginx_dependants//$'\n'/ }"
apt_remove nginx libnginx-mod-http-fancyindex
# from here on a refusal of apt (a broken or pinned package) stops nothing: nginx is gone, and the apps would stay on
# 127.0.0.1, out of reach. In a subshell, which apt_remove ends when it fails
(apt_remove --purge 'nginx-*') || echo_warn "apt did not delete the settings of nginx's packages (see $log): run apt-get purge 'nginx-*' before box install nginx, or nginx comes back without its nginx.conf"
# not before apt agreed to remove it: a removal it refuses would leave every site down
systemctl stop -q nginx 2> /dev/null
# vsftpd reads the Let's Encrypt certificate in /etc/nginx/ssl, deleted below: it would no longer start. Back to the
# snakeoil one, which box install letsencrypt replaces again
if grep -qs '^rsa_cert_file=/etc/nginx/ssl/' /etc/vsftpd.conf; then
    sed -i -e 's|^rsa_cert_file=/etc/nginx/ssl/.*|rsa_cert_file=/etc/ssl/certs/ssl-cert-snakeoil.pem|' \
        -e 's|^rsa_private_key_file=/etc/nginx/ssl/.*|rsa_private_key_file=/etc/ssl/private/ssl-cert-snakeoil.key|' /etc/vsftpd.conf
    systemctl try-restart vsftpd
    echo_warn "vsftpd now uses a self-signed certificate for FTPS: run box install letsencrypt after box install nginx to give it back the Let's Encrypt one"
fi
# apt would also remove every package that depends on PHP (php-common is under all of them); pkg-php-tools and
# dh-php come with php-dev, a recommends of it
php_dependants=$(apt_dependants php-common | grep -vE '^(php([0-9.]+)?(-|$)|pkg-php-tools$|dh-php$)')
if [[ -f /install/.nextcloud.lock ]]; then
    echo_warn "PHP stays: Nextcloud, still installed, runs on it"
elif recorded=$(swizdb get nginx/packages 2> /dev/null) && [[ " $recorded " != *" php-common "* ]]; then
    echo_warn "PHP stays: the server had it before nginx"
elif [[ -n $php_dependants ]]; then
    echo_warn "PHP stays, removing it would also remove: ${php_dependants//$'\n'/ }"
elif ! (
    apt_remove php php-cli php-fpm php-dev php-xml php-curl php-xmlrpc php-json php-opcache
    apt_remove --purge 'php-*'
); then
    echo_warn "apt could not remove PHP (see $log): it stays, with /etc/php. Once apt works again: apt-get purge 'php*'"
else
    # the modules removed before without a purge (box remove nextcloud): installed again, they would not write their settings
    # deleted here, and PHP would not load them
    mapfile -t php_left < <(dpkg-query -W -f='${db:Status-Status} ${Package}\n' 'php*' 2> /dev/null | awk '$1 == "config-files" {print $2}')
    ((${#php_left[@]})) && dpkg --purge "${php_left[@]}" >> "$log" 2>&1
    rm -rf /etc/php
    swizdb clear nginx/packages > /dev/null 2>&1
fi

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
# ruTorrent needs nginx and goes with it. First: the other download listings, still there, keep the folders they go through.
# Without the lock too: a removal that could not move the users' settings left them in its folder
if [[ -f /install/.rutorrent.lock || -d /srv/rutorrent ]]; then
    # rm would empty the profiles through the mount
    if ! rutorrent_profiles_unmount; then
        echo_warn "/srv/rutorrent/share/users is still mounted, /srv/rutorrent was kept"
        rutorrent_teardown keep-files
    # the users' settings and share links stay unless the master asks; RUTORRENT_PURGE=yes answers without a question
    elif rutorrent_keep_profiles; then
        rutorrent_teardown
    else
        echo_warn "Could not move the users' ruTorrent settings to ${rutorrent_kept} (full disk? see $log): they stay in /srv/rutorrent/share/users"
        rutorrent_teardown keep-files
    fi
    echo_warn "ruTorrent needs nginx and was removed with it: run box install rutorrent after box install nginx to get it back"
fi

# and the copy nginx keeps of Dispatcharr's images
rm -rf /etc/nginx /var/cache/swizzin-dispatcharr
# acme.sh would go on renewing into /etc/nginx/ssl and fail each time. After the apt removal, which can stop this
# script with nginx still there. This also drops the post-hooks of vsftpd and ZNC. box install letsencrypt after
# box install nginx asks for the certificate again
le_uninstall

rm -f "$nginx_restart_dropin"
nginx_f2b_jail_remove
rmdir --ignore-fail-on-non-empty "${nginx_restart_dropin%/*}" 2> /dev/null
systemctl daemon-reload
rm_if_exists "/srv/fancyindex/flat-theme"
rmdir --ignore-fail-on-non-empty /srv/fancyindex 2> /dev/null

# Organizr needs nginx and goes with it; its files (config and database included) stay out of /srv, which a later
# box install nginx serves to anyone without a password
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
if [[ -d /srv/organizr || -d /srv/organizr_db ]]; then
    # a folder of its own each time: an earlier copy may still be there. mktemp makes it root's only
    organizr_saved=$(mktemp -d "/root/organizr-saved-$(date +%Y%m%d)-XXXXXX") || organizr_saved=
    for d in /srv/organizr /srv/organizr_db; do
        [[ -d $d ]] || continue
        if [[ -n $organizr_saved ]] && mv "$d" "$organizr_saved/" 2>> "$log"; then
            organizr_moved=1
        else
            # a later box install nginx serves /srv as plain files, as www-data, which owns these
            chown -h root:root "$d"
            chmod 700 "$d"
            echo_warn "Could not move ${d} out of the web folder (full disk? see $log): it stays there, closed to nginx, and the copy in ${organizr_saved:-/root} is not complete. Move or delete it before box install organizr"
        fi
    done
    if [[ -n $organizr_moved ]]; then
        echo_warn "Organizr was removed with nginx: its files, settings and database included, are in ${organizr_saved} (delete it if you do not need them)"
    fi
fi
organizr_teardown

# LibreSpeed needs nginx and goes with it, as ruTorrent does: it keeps no data
if [[ -f /install/.librespeed.lock ]]; then
    #shellcheck source=sources/functions/librespeed
    . /etc/swizzin/sources/functions/librespeed
    librespeed_teardown
    echo_warn "LibreSpeed needs nginx and was removed with it: run box install librespeed after box install nginx to get it back"
fi

# only nginx reaches these: they are on a socket, or some of their pages ask for no login
declare -A nginx_only=([dispatcharr]=Dispatcharr [maintainerr]=Maintainerr [netdata]=Netdata [seerr]=Seerr
    [swizdash]=swizdash [transfersh]=transfer.sh)
# each of the others puts itself back on its own port, once it has a login, with its <app>_off_nginx in sources/functions,
# in a subshell: none stops the others
for app in $(_get_installed_apps); do
    if [[ -n ${nginx_only[$app]} ]]; then
        echo_warn "${nginx_only[$app]} cannot be reached without nginx: install nginx again, or remove ${nginx_only[$app]}"
        continue
    fi
    helper=$(grep -lsF "function ${app}_off_nginx()" /etc/swizzin/sources/functions/*) || continue
    # shellcheck source=/dev/null # found by its content
    (. "$helper" && "${app}_off_nginx") || echo_warn "${app} may not be back on its own port (see $log)"
done

if [[ -n $hsts_host ]]; then
    echo_warn "Browsers that opened https://${hsts_host} only use HTTPS for that name, on every port, for 6 months after their last visit: the http:// addresses above do not open there, nor the https:// ones with a self-signed certificate. Use the server's IP address in place of the name, or run box install nginx, then box install letsencrypt"
fi

rm /install/.nginx.lock

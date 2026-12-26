#!/bin/bash

# Nextcloud stays, out of reach without nginx, and no script of scripts/nginx writes its config: box install nginx puts
# this copy back
if [[ -f /install/.nextcloud.lock && -f /etc/nginx/apps/nextcloud.conf ]]; then
    cp -p /etc/nginx/apps/nextcloud.conf /root/nextcloud.nginx.conf
    echo_warn "Nextcloud cannot be reached without nginx. Its nginx config is kept in /root/nextcloud.nginx.conf, which box install nginx puts back. Or remove Nextcloud"
fi

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
# ZNC keeps its own copy, in znc.pem, but the renewals no longer reach it
if [[ -f /install/.znc.lock ]] && le_cert_ready "$(awk '/server_name/ {sub(/;/, "", $2); print $2; exit}' /etc/nginx/sites-enabled/default 2> /dev/null)"; then
    echo_warn "ZNC keeps its copy of the Let's Encrypt certificate, no longer renewed: run box install letsencrypt after box install nginx before it expires"
fi
# ssl-cert stays: cups and postgresql-common depend on it, vsftpd uses its certificate, and apt would remove
# what depends on it
nginx_dependants=$(apt_dependants nginx libnginx-mod-http-fancyindex | grep -vE '^(nginx|libnginx-mod-|python3-certbot-nginx$)')
[[ -n $nginx_dependants ]] && echo_warn "Removing nginx also removes: ${nginx_dependants//$'\n'/ }"
apt_remove nginx libnginx-mod-http-fancyindex
apt_remove --purge 'nginx-*'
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
elif [[ -n $php_dependants ]]; then
    echo_warn "PHP stays, removing it would also remove: ${php_dependants//$'\n'/ }"
else
    apt_remove php php-cli php-fpm php-dev php-xml php-curl php-xmlrpc php-json php-opcache
    apt_remove --purge 'php-*'
    rm -rf /etc/php
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
# ruTorrent's download listing goes first: the other listings, still there, keep the folders they go through
if [[ -f /install/.rutorrent.lock ]]; then
    served=$(_served_rel /etc/nginx/apps/rindex.conf torrents/rtorrent)
    rm -f /etc/nginx/apps/rindex.conf
    for u in $(_get_user_list); do
        _www_acl_drop "$u" "$served" >> "$log" 2>&1
    done
    rutorrent_geoip_remove
fi

rm -rf /etc/nginx
# acme.sh would go on renewing into /etc/nginx/ssl and fail each time. After the apt removal, which can stop this
# script with nginx still there. This also drops the post-hooks of vsftpd and ZNC. box install letsencrypt after
# box install nginx asks for the certificate again
le_uninstall

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
rm -f "$nginx_restart_dropin"
nginx_f2b_jail_remove
rmdir --ignore-fail-on-non-empty "${nginx_restart_dropin%/*}" 2> /dev/null
systemctl daemon-reload
# rm would empty the profiles through the mount
if rutorrent_profiles_unmount; then
    # the users' settings and share links stay unless the master asks; RUTORRENT_PURGE=yes answers without a question
    if [[ ! -f /install/.rutorrent.lock ]] || rutorrent_keep_profiles; then
        rutorrent_gone=1
    else
        echo_warn "Could not move the users' ruTorrent settings to ${rutorrent_kept} (full disk? see $log): they stay in /srv/rutorrent/share/users"
    fi
else
    echo_warn "/srv/rutorrent/share/users is still mounted, /srv/rutorrent was kept"
fi
if [[ -n $rutorrent_gone ]]; then
    rutorrent_remove_account
else
    # a later box install nginx serves /srv as plain files: closed until ruTorrent is installed again, which opens it.
    # Its account stays, as it owns files there
    chmod 700 /srv/rutorrent
fi
rtorrent_socket_acl_sync
rm_if_exists "/install/.rutorrent.nosymfollow.failed"
rm -f /install/.rutorrent.nginx-php.failed /install/.rutorrent.tag /install/.rutorrent.account.foreign
[[ -f /install/.rutorrent.lock ]] && echo_warn "ruTorrent needs nginx and was removed with it: run box install rutorrent after box install nginx to get it back"
if [[ -n $rutorrent_gone ]]; then rm_if_exists "/srv/rutorrent"; fi
rm_if_exists "/install/.rutorrent.lock"

# share.php is ruTorrent's
rm_if_exists "/srv/fancyindex/flat-theme"
rm -f /srv/fancyindex/share.php
rmdir --ignore-fail-on-non-empty /srv/fancyindex 2> /dev/null

# Organizr needs nginx and goes with it; its files (config and database included) stay out of /srv, which a later
# box install nginx serves to anyone without a password
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
organizr_f2b_remove
if [[ -d /srv/organizr || -d /srv/organizr_db ]]; then
    install -d -m 700 /root/organizr-saved
    for d in /srv/organizr /srv/organizr_db; do
        [[ -d $d ]] && mv "$d" /root/organizr-saved/
    done
    echo_warn "Organizr was removed with nginx: its files, settings and database included, are in /root/organizr-saved (delete it if you do not need them)"
fi
rm_if_exists "/install/.organizr.lock"

# LibreSpeed needs nginx and goes with it, as ruTorrent does: it keeps no data. .new and .old are left by an interrupted
# upgrade
if [[ -f /install/.librespeed.lock ]]; then
    rm -rf /srv/librespeed /srv/librespeed.new /srv/librespeed.old
    rm -f /install/.librespeed.lock
    echo_warn "LibreSpeed needs nginx and was removed with it: run box install librespeed after box install nginx to get it back"
fi

# Without nginx, Transmission's own port is the only way in again
if [[ -f /install/.transmission.lock ]]; then
    #shellcheck source=sources/functions/transmission
    . /etc/swizzin/sources/functions/transmission
    for u in $(_get_user_list); do
        [[ -f /home/${u}/.config/transmission-daemon/settings.json ]] || continue
        transmission_rpc_is_local "$u" || continue
        active=$(systemctl is-active transmission@"$u")
        systemctl stop transmission@"$u"
        if transmission_rpc_local "$u" 0.0.0.0; then
            echo_warn "Transmission of $u is now on http://<your server>:$(_as_user "$u" jq -r '(.["rpc-port"] // .rpc_port) | numbers' "/home/${u}/.config/transmission-daemon/settings.json")/transmission/web/, plain HTTP: passwords cross the network unencrypted"
        else
            echo_warn "Transmission of $u still only listens on 127.0.0.1"
        fi
        if [[ $active == "active" ]]; then systemctl start transmission@"$u"; fi
    done
fi

# Same for Deluge's web interface, back to its install defaults without nginx
if [[ -f /install/.deluge.lock ]]; then
    #shellcheck source=sources/functions/deluge
    . /etc/swizzin/sources/functions/deluge
    for u in $(_get_user_list); do
        [[ -f /home/${u}/.config/deluge/web.conf ]] || continue
        [[ $(deluge_web_interface "$u") == 127.0.0.1 ]] || continue
        active=$(systemctl is-active deluge-web@"$u")
        systemctl stop deluge-web@"$u"
        if deluge_web_listen "$u" 0.0.0.0 true; then
            echo_warn "Deluge web interface of $u is now on https://<your server>:$(_as_user "$u" grep -m1 -oP '"port":\s*\K[0-9]+' "/home/${u}/.config/deluge/web.conf"), open to the network with a self-signed certificate and its own password"
        else
            echo_warn "Deluge web interface of $u still only listens on 127.0.0.1"
        fi
        if [[ $active == "active" ]]; then systemctl start deluge-web@"$u"; fi
    done
fi

# NZBGet back on its own port, open to the network, HTTPS too, as installed without nginx: it has its own password
if [[ -f /install/.nzbget.lock ]]; then
    #shellcheck source=sources/functions/nzbget
    . /etc/swizzin/sources/functions/nzbget
    for u in $(_get_master_username); do
        conf=/home/${u}/nzbget/nzbget.conf
        _as_user "$u" grep -qsx 'ControlIP=127.0.0.1' "$conf" || continue
        p=$(nzbget_password "$u") && [[ $p != tegbzn6789 ]]
        rc=$?
        unset p
        if ((rc != 0)); then
            echo_warn "NZBGet of $u has no password of its own, so it stays on 127.0.0.1: set ControlPassword in ${conf}, then ControlIP to 0.0.0.0"
            continue
        fi
        active=$(systemctl is-active nzbget@"$u")
        if _rewrite_file "$u" "$conf" sed -e 's/^ControlIP=127\.0\.0\.1$/ControlIP=0.0.0.0/' -e 's/^SecureControl=no$/SecureControl=yes/'; then
            if [[ $active == "active" ]]; then systemctl restart nzbget@"$u"; fi
            echo_warn "NZBGet of $u is now on http://<your server>:$(_as_user "$u" sed -n 's/^ControlPort=\([0-9]*\)$/\1/p' "$conf"), plain HTTP: passwords cross the network unencrypted"
        else
            echo_warn "NZBGet of $u still only listens on 127.0.0.1 (see $log)"
        fi
    done
fi

# Shell in a Box back to its package settings without nginx
if [[ -f /etc/systemd/system/shellinabox.service.d/swizzin-nginx.conf ]]; then
    rm -f /etc/systemd/system/shellinabox.service.d/swizzin-nginx.conf
    systemctl daemon-reload
    if systemctl -q is-active shellinabox; then systemctl restart shellinabox; fi
    if grep -q '^SHELLINABOX_ARGS=".*--localhost-only' /etc/default/shellinabox 2> /dev/null; then
        echo_warn "Shell in a Box now only answers this server, on 127.0.0.1:4200"
    else
        echo_warn "Shell in a Box is now on port 4200, open to the network: its login prompt no longer has the site password in front"
    fi
fi

# transfer.sh stays on 127.0.0.1: without nginx, nothing would ask for the password on uploads
if [[ -f /install/.transfersh.lock ]]; then
    echo_warn "transfer.sh cannot be reached without nginx: install nginx again, or remove transfer.sh"
fi

# Netdata stays on its socket, for nginx only: it has no login, so on a port it would show the server's state to anyone
if [[ -f /install/.netdata.lock ]]; then
    echo_warn "Netdata cannot be reached without nginx: install nginx again, or remove Netdata"
fi

# Dispatcharr stays on 127.0.0.1: its interface, WebSockets and static files share one address only through nginx
if [[ -f /install/.dispatcharr.lock ]]; then
    echo_warn "Dispatcharr cannot be reached without nginx: install nginx again, or remove Dispatcharr"
fi

# Maintainerr stays on its socket, for nginx only: it has no login, so on a port anyone could delete media through it
if [[ -f /install/.maintainerr.lock ]]; then
    echo_warn "Maintainerr cannot be reached without nginx: install nginx again, or remove Maintainerr"
fi

# Seerr stays on 127.0.0.1: without nginx, nothing would guard its setup page, and Plex tokens and passwords would cross the network unencrypted
if [[ -f /install/.seerr.lock ]]; then
    echo_warn "Seerr cannot be reached without nginx: install nginx again, or remove Seerr"
fi

# swizdash keeps running: it only listens on a local socket, and box install nginx brings it back
if [[ -f /install/.swizdash.lock ]]; then
    echo_warn "swizdash cannot be reached without nginx: install nginx again, or remove swizdash"
fi

# Gotify back on its own port, open to the network, its cookie no longer HTTPS only
if [[ -f /install/.gotify.lock ]]; then
    #shellcheck source=sources/functions/gotify
    . /etc/swizzin/sources/functions/gotify
    runuser -u "$(_get_master_username)" -- sed -i '/^GOTIFY_SERVER_\(LISTENADDR\|TRUSTEDPROXIES\|SECURECOOKIE\)=/d' "$(_gotify_dir)/gotify-server.env"
    systemctl try-restart gotify
    echo_warn "Gotify is now on http://<your server>:$(cd / && runuser -u "$(_get_master_username)" -- sed -n 's/^GOTIFY_SERVER_PORT=\([0-9]*\)$/\1/p' "$(_gotify_dir)/gotify-server.env"), plain HTTP: passwords cross the network unencrypted"
fi

# FileBrowser Quantum back on its own port at the root, open to the network: it has its own login
if [[ -f /install/.filebrowserquantum.lock ]]; then
    #shellcheck source=sources/functions/filebrowserquantum
    . /etc/swizzin/sources/functions/filebrowserquantum
    runuser -u "$(_get_master_username)" -- sed -i -e 's|^  listen: .*|  listen: 0.0.0.0|' -e 's|^  baseURL: .*|  baseURL: /|' \
        -e '/^  trustProxyHeaders: /d' -e '/^  trustedProxies:$/,/^\S\|^  \S/{/^  trustedProxies:$/d;/^    - /d}' "$(_fbq_config)"
    systemctl try-restart filebrowserquantum
    echo_warn "FileBrowser Quantum is now on http://<your server>:$(sed -n 's/^  port: \([0-9]*\)$/\1/p' "$(_fbq_config)"), plain HTTP: passwords cross the network unencrypted"
fi

# Kavita, Komga, Navidrome and Ombi back on their own port at the root, open to the network once they have an admin
if [[ -f /install/.kavita.lock ]]; then
    #shellcheck source=sources/functions/kavita
    . /etc/swizzin/sources/functions/kavita
    ip=127.0.0.1
    [[ -f $kavita_dir/config/.swizzin-open ]] && ip=""
    active=$(systemctl is-active kavita)
    systemctl stop kavita
    _kavita_set ".IpAddresses = \"$ip\" | .BaseUrl = \"/\""
    if [[ $active == "active" ]]; then systemctl start kavita; fi
    if [[ -z $ip ]]; then
        echo_warn "Kavita is now on http://<your server>:$(kavita_port), plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Kavita has no admin yet, so it stays on 127.0.0.1: run box upgrade kavita to make the master its admin and open it"
    fi
fi
if [[ -f /install/.komga.lock ]]; then
    #shellcheck source=sources/functions/komga
    . /etc/swizzin/sources/functions/komga
    config=$(_komga_config)
    ip=127.0.0.1
    [[ -f $config/.swizzin-open ]] && ip=0.0.0.0
    active=$(systemctl is-active komga)
    systemctl stop komga
    _rewrite_file "$(_get_master_username)" "$config/application.yml" sed -e "s|^  address: .*|  address: $ip|" -e 's|^    context-path: .*|    context-path: /|' ||
        echo_warn "Could not move Komga to its own port (see $log)"
    if [[ $active == "active" ]]; then systemctl start komga; fi
    if [[ $ip == 0.0.0.0 ]]; then
        echo_warn "Komga is now on http://<your server>:$(cd / && runuser -u "$(_get_master_username)" -- sed -n 's/^  port: \([0-9]*\)$/\1/p' "$config/application.yml"), plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Komga is not claimed yet, so it stays on 127.0.0.1: run box upgrade komga to claim it for the master and open it"
    fi
fi
if [[ -f /install/.navidrome.lock ]]; then
    #shellcheck source=sources/functions/navidrome
    . /etc/swizzin/sources/functions/navidrome
    runuser -u "$(_get_master_username)" -- sed -ri -e 's|^Address = .*|Address = "0.0.0.0"|' -e 's|^BaseUrl = .*|BaseUrl = ""|' "$(navidrome_dir)/navidrome.toml"
    systemctl try-restart navidrome
    echo_warn "Navidrome is now on http://<your server>:$(_as_user "$(_get_master_username)" sed -rn 's|^Port = "(.*)"|\1|p' "$(navidrome_dir)/navidrome.toml"), plain HTTP: passwords cross the network unencrypted"
fi
if [[ -f /install/.ombi.lock ]]; then
    #shellcheck source=sources/functions/ombi
    . /etc/swizzin/sources/functions/ombi
    ombi_listen 0.0.0.0
    echo_warn "Ombi is now on http://<your server>:3000, plain HTTP: passwords cross the network unencrypted"
fi

# Jackett back on every address, once it has its own admin password
if [[ -f /install/.jackett.lock ]]; then
    #shellcheck source=sources/functions/jackett
    . /etc/swizzin/sources/functions/jackett
    master=$(_get_master_username)
    if runuser -u "$master" -- jq -e '(.AdminPassword // "") != ""' "$(jackett_config)" > /dev/null; then
        active=$(systemctl is-active jackett@"$master")
        # it writes its config when it stops
        systemctl stop jackett@"$master"
        _jackett_set '.AllowExternal = true'
        if [[ $active == "active" ]]; then systemctl start jackett@"$master"; fi
        echo_warn "Jackett is now on http://<your server>:9117/jackett/, plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Jackett has no admin password, so it stays on 127.0.0.1: set one in its dashboard (port 9117 through an SSH tunnel), then run box install nginx and box remove nginx again"
    fi
fi

# Tautulli back on its own port at the root, open to the network once it has its own login
if [[ -f /install/.tautulli.lock ]]; then
    #shellcheck source=sources/functions/tautulli
    . /etc/swizzin/sources/functions/tautulli
    if [[ -n $(tautulli_username) ]]; then
        active=$(systemctl is-active tautulli)
        # it writes its config when it stops
        systemctl stop tautulli
        _tautulli_set http_host 0.0.0.0
        _tautulli_set http_root '""'
        if [[ $active == "active" ]]; then systemctl start tautulli; fi
        echo_warn "Tautulli is now on http://<your server>:8181, plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Tautulli has no login, so it stays on 127.0.0.1: set one in its Settings > Web Interface (port 8181 through an SSH tunnel), then run box install nginx and box remove nginx again"
    fi
fi

# Requestrr back on its own port at the root, open to the network: it has its own login
if [[ -f /install/.requestrr.lock ]]; then
    #shellcheck source=sources/functions/requestrr
    . /etc/swizzin/sources/functions/requestrr
    sed -i -e 's|^Environment=Kestrel__Endpoints__Http__Url=http://127\.0\.0\.1:|Environment=Kestrel__Endpoints__Http__Url=http://0.0.0.0:|' \
        -e 's|^Environment=REQUESTRR_BASE_URL=.*|Environment=REQUESTRR_BASE_URL=/|' "$requestrr_unit"
    systemctl daemon-reload
    systemctl try-restart requestrr
    echo_warn "Requestrr is now on http://<your server>:$(requestrr_port), plain HTTP: passwords cross the network unencrypted"
fi

# Resilio Sync's web UI back on the server's address, port 8888, with its self-signed certificate and its own login
if [[ -f /install/.btsync.lock ]]; then
    #shellcheck source=sources/functions/btsync
    . /etc/swizzin/sources/functions/btsync
    if btsync_set_listen "$(btsync_public_ip):${btsync_port}"; then
        echo_warn "Resilio Sync is now on https://<your server>:${btsync_port}/gui/ with a self-signed certificate: accept the browser warning"
    else
        echo_warn "Could not move Resilio Sync's web UI off 127.0.0.1 (see $log): set webui.listen in $btsync_conf, then restart resilio-sync"
    fi
fi

# Listenarr back on its own port, open to the network: it has its own login
if [[ -f /install/.listenarr.lock ]]; then
    #shellcheck source=sources/functions/listenarr
    . /etc/swizzin/sources/functions/listenarr
    active=$(systemctl is-active listenarr)
    sed -i 's|^Environment=ASPNETCORE_URLS=http://127.0.0.1:|Environment=ASPNETCORE_URLS=http://0.0.0.0:|' "$listenarr_unit"
    systemctl daemon-reload
    if [[ $active == "active" ]]; then systemctl restart listenarr; fi
    echo_warn "Listenarr is now on http://<your server>:$(listenarr_port), plain HTTP: passwords cross the network unencrypted"
fi

# Superstation back on its own port, open to the network: it has its own site password
if [[ -f /install/.superstation.lock ]]; then
    #shellcheck source=sources/functions/superstation
    . /etc/swizzin/sources/functions/superstation
    active=$(systemctl is-active superstation)
    sed -i -e 's/^Environment=HOST=.*/Environment=HOST=0.0.0.0/' \
        -e 's/^Environment=TRUST_PROXY=.*/Environment=TRUST_PROXY=0/' "$superstation_unit"
    systemctl daemon-reload
    if [[ $active == "active" ]]; then systemctl restart superstation; fi
    echo_warn "Superstation is now on http://<your server>:$(superstation_port), plain HTTP: passwords cross the network unencrypted"
fi

# Uptime Kuma back on its own port, open to the network: it has its own login
if [[ -f /install/.uptimekuma.lock ]]; then
    #shellcheck source=sources/functions/uptimekuma
    . /etc/swizzin/sources/functions/uptimekuma
    active=$(systemctl is-active uptimekuma)
    sed -i 's/^Environment=UPTIME_KUMA_HOST=.*/Environment=UPTIME_KUMA_HOST=0.0.0.0/' "$uptimekuma_unit"
    systemctl daemon-reload
    if [[ $active == "active" ]]; then systemctl restart uptimekuma; fi
    echo_warn "Uptime Kuma is now on http://<your server>:$(uptimekuma_port), plain HTTP: passwords cross the network unencrypted"
fi

# Notifiarr back on its own port, open to the network: it has its own login
if [[ -f /install/.notifiarr.lock ]]; then
    #shellcheck source=sources/functions/notifiarr
    . /etc/swizzin/sources/functions/notifiarr
    notifiarr_listen 0.0.0.0
    echo_warn "Notifiarr is now on http://<your server>:$(notifiarr_port)/notifiarr/, plain HTTP: passwords cross the network unencrypted"
fi

# Sportarr back on its own port at the root, open to the network: it asks for the master's login itself, not on every path
if [[ -f /install/.sportarr.lock ]]; then
    #shellcheck source=sources/functions/sportarr
    . /etc/swizzin/sources/functions/sportarr
    sportarr_listen '*' ''
    sportarr_warn_no_nginx
fi

# jfa-go back on its own port, open to the network, once its setup is done: its setup page asks no login
if [[ -f /install/.jfago.lock ]]; then
    #shellcheck source=sources/functions/jfago
    . /etc/swizzin/sources/functions/jfago
    if jfago_setup_done; then
        rm -f "$jfago_nginx_dropin"
        rmdir --ignore-fail-on-non-empty "${jfago_nginx_dropin%/*}" 2> /dev/null
        systemctl daemon-reload
        systemctl try-restart jfago
        echo_warn "jfa-go is now on http://<your server>:8056/jfa-go/, plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "jfa-go stays on 127.0.0.1: finish its setup on http://localhost:8056 through an SSH tunnel (ssh -L 8056:127.0.0.1:8056 <user>@<your server>), then open it to the network with rm ${jfago_nginx_dropin} && systemctl daemon-reload && systemctl restart jfago"
    fi
fi

# The apps below back on every address, at the same path, once they have a login of their own: the master's is given
# to those that have none. Otherwise they stay on 127.0.0.1, out of reach
master=$(_get_master_username)
masterpass=$(_get_user_password "$master")
# _now_open <app> <url>: says where the app is now
_now_open() {
    echo_warn "${1} is now on ${2}, plain HTTP: passwords cross the network unencrypted"
}

#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
for app in sonarr radarr lidarr prowlarr; do
    [[ -f /install/.${app}.lock ]] || continue
    xml=/home/${master}/.config/${app^}/config.xml
    # the master's login, as behind nginx, in place of none
    if [[ $(servarr_login_method "$app") == None ]]; then
        servarr_login_on "$app" "$master" "$masterpass" ||
            echo_warn "${app^} could not get the login of ${master} (see $log)"
    fi
    if [[ $(servarr_login_method "$app") =~ ^(Forms|Basic)$ ]]; then
        active=$(systemctl is-active "$app")
        # it writes config.xml when it stops
        [[ $active == active ]] && systemctl stop "$app"
        (cd / && runuser -u "$master" -- sed -i 's#<BindAddress>127.0.0.1</BindAddress>#<BindAddress>*</BindAddress>#' "$xml")
        [[ $active == active ]] && systemctl start "$app"
        url=$(servarr_api "$app") && url=${url% *} && _now_open "${app^}" "${url/127.0.0.1/<your server>}/"
    else
        echo_warn "${app^} has no login of its own, so it stays on 127.0.0.1: set one in its Settings > General (through an SSH tunnel), then BindAddress to * in ${xml}"
    fi
done

if [[ -f /install/.bazarr.lock ]]; then
    #shellcheck source=sources/functions/bazarr
    . /etc/swizzin/sources/functions/bazarr
    bazarr_has_login || bazarr_set_login "$master" "$masterpass" own
    if bazarr_has_login; then
        active=$(systemctl is-active bazarr)
        [[ $active == active ]] && systemctl stop bazarr
        (cd / && runuser -u "$(stat -c %U /opt/bazarr)" -- sed -i '/^general:$/,/^[^ ]/ s|^  ip: .*|  ip: 0.0.0.0|' "$bazarr_config")
        [[ $active == active ]] && systemctl start bazarr
        _now_open Bazarr "http://<your server>:6767/bazarr/"
    else
        echo_warn "Bazarr has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
fi

if [[ -f /install/.calibrecs.lock ]]; then
    if grep -q '^ExecStart=.* --enable-auth' /etc/systemd/system/calibrecs.service; then
        sed -E -i '/ExecStart=/ s/ --listen-on 127\.0\.0\.1 --url-prefix \/calibrecs( --auth-mode basic)?//g' /etc/systemd/system/calibrecs.service
        systemctl daemon-reload
        systemctl try-restart calibrecs
        _now_open "The Calibre content server" "http://<your server>:8089/"
    else
        echo_warn "The Calibre content server has no login, so it stays on 127.0.0.1: add --enable-auth to ExecStart in /etc/systemd/system/calibrecs.service and run systemctl daemon-reload && systemctl restart calibrecs, then box install nginx and box remove nginx again"
    fi
fi

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard
for app in medusa sickchill sickgear; do
    [[ -f /install/.${app}.lock && -f /opt/${app}/config.ini ]] || continue
    sickbeard_has_login "$app" || sickbeard_set_login "$app" "$master" "$masterpass"
    if sickbeard_has_login "$app"; then
        active=$(systemctl is-active "$app")
        # it writes its config when it stops
        [[ $active == active ]] && systemctl stop "$app"
        (cd / && runuser -u "$(stat -c %U "/opt/$app")" -- sed -i 's/^\([[:space:]]*web_host = \).*/\10.0.0.0/' "/opt/$app/config.ini")
        [[ $active == active ]] && systemctl start "$app"
        _now_open "${app^}" "http://<your server>:8081/${app}/"
    else
        echo_warn "${app^} has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
done

if [[ -f /install/.mylar.lock ]]; then
    #shellcheck source=sources/functions/mylar
    . /etc/swizzin/sources/functions/mylar
    mylar_has_login "$master" || mylar_set_login "$master" "$masterpass" own
    if mylar_has_login "$master"; then
        active=$(systemctl is-active mylar)
        [[ $active == active ]] && systemctl stop mylar
        (cd / && runuser -u "$master" -- sed -i 's/^http_host = .*/http_host = 0.0.0.0/' "/home/${master}/.config/mylar/config.ini")
        [[ $active == active ]] && systemctl start mylar
        _now_open Mylar "http://<your server>:$(mylar_port "$master")/mylar/"
    else
        echo_warn "Mylar has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
fi

if [[ -f /install/.nzbhydra.lock ]]; then
    #shellcheck source=sources/functions/nzbhydra
    . /etc/swizzin/sources/functions/nzbhydra
    # given only where NZBHydra has no account yet
    if ! nzbhydra_has_login "$master" && (cd / && runuser -u "$master" -- grep -qsE '^ +users: \[ *\]$' "$(nzbhydra_config "$master")"); then
        nzbhydra_set_login "$master" "$masterpass"
    fi
    if nzbhydra_has_login "$master"; then
        active=$(systemctl is-active nzbhydra)
        [[ $active == active ]] && systemctl stop nzbhydra
        (cd / && runuser -u "$master" -- sed -i 's/^\( *host: \)"\?127\.0\.0\.1"\?$/\1"0.0.0.0"/' "$(nzbhydra_config "$master")")
        [[ $active == active ]] && systemctl start nzbhydra
        _now_open NZBHydra "http://<your server>:5076/nzbhydra/"
    else
        echo_warn "NZBHydra has no login of its own, so it stays on 127.0.0.1: turn it on in its Config > Authorization (through an SSH tunnel), then set host to 0.0.0.0 in $(nzbhydra_config "$master")"
    fi
fi

# SABnzbd has had its password since its install
if [[ -f /install/.sabnzbd.lock ]]; then
    active=$(systemctl is-active sabnzbd)
    # it writes its config when it stops
    [[ $active == active ]] && systemctl stop sabnzbd
    (cd / && runuser -u "$master" -- sed -i 's/^host = 127\.0\.0\.1$/host = 0.0.0.0/' "/home/${master}/.config/sabnzbd/sabnzbd.ini")
    [[ $active == active ]] && systemctl start sabnzbd
    _now_open SABnzbd "http://<your server>:65080/sabnzbd/"
fi

# calibre-web has had its admin login since its install, unless it still has the default password
if [[ -f /install/.calibreweb.lock ]] && grep -q '^ExecStart=.* -i 127\.0\.0\.1' /etc/systemd/system/calibreweb.service; then
    #shellcheck source=sources/functions/calibreweb
    . /etc/swizzin/sources/functions/calibreweb
    # only on a sure answer: calibre-web creates app.db with admin123 when it starts without one
    cw_state=$(calibreweb_admin_state)
    if [[ $cw_state =~ ^(changed|renamed)$ ]]; then
        sed -i '/^ExecStart=/ s/ -i 127\.0\.0\.1//g' /etc/systemd/system/calibreweb.service
        systemctl daemon-reload
        systemctl try-restart calibreweb
        _now_open calibre-web "http://<your server>:8083/"
    elif [[ $cw_state == default ]]; then
        echo_warn "calibre-web's admin still has the default password admin123, so it stays on 127.0.0.1: change it in calibre-web's settings (port 8083 through an SSH tunnel), then remove -i 127.0.0.1 from ExecStart in /etc/systemd/system/calibreweb.service and run systemctl daemon-reload && systemctl restart calibreweb"
    else
        echo_warn "Could not check calibre-web's admin password (see $log), so it stays on 127.0.0.1: once admin123 no longer logs in, remove -i 127.0.0.1 from ExecStart in /etc/systemd/system/calibreweb.service, then run systemctl daemon-reload && systemctl restart calibreweb"
    fi
fi

# The Lounge has its own login, the master's
if [[ -f /install/.lounge.lock ]] && _as_user lounge grep -qs 'host: "127.0.0.1",' /opt/lounge/.thelounge/config.js; then
    if _rewrite_file lounge /opt/lounge/.thelounge/config.js sed -e 's/host: "127\.0\.0\.1",/host: undefined,/' -e 's/reverseProxy: true,/reverseProxy: false,/'; then
        systemctl try-restart lounge
        _now_open "The Lounge" "http://<your server>:9000/"
    else
        echo_warn "The Lounge still only listens on 127.0.0.1 (see $log)"
    fi
fi

# Each user's qBittorrent has had its login since its install
if [[ -f /install/.qbittorrent.lock ]]; then
    #shellcheck source=sources/functions/qbittorrent
    . /etc/swizzin/sources/functions/qbittorrent
    for u in $(_get_user_list); do
        [[ $(qbittorrent_webui_setting "$u" Address) == 127.0.0.1 ]] || continue
        active=$(systemctl is-active qbittorrent@"$u")
        # it writes its config when it stops
        systemctl stop qbittorrent@"$u"
        if _rewrite_file "$u" "/home/${u}/.config/qBittorrent/qBittorrent.conf" sed -e 's|^WebUI\\Address=127\.0\.0\.1$|WebUI\\Address=*|' -e '/^\[WebUI\]/,/^\[/ s|^Address=127\.0\.0\.1$|Address=*|'; then
            _now_open "qBittorrent of $u" "http://<your server>:$(qbittorrent_webui_setting "$u" Port)/"
        else
            echo_warn "qBittorrent of $u still only listens on 127.0.0.1 (see $log)"
        fi
        [[ $active == active ]] && systemctl start qbittorrent@"$u"
    done
fi

# Each user's autobrr and qui, and the master's Netronome and shinkro, have had their login since their install. autobrr goes to the root
# of its port: its default (legacy) base URL mode only works behind a proxy that strips /autobrr/
for app in autobrr netronome qui shinkro; do
    [[ -f /install/.${app}.lock ]] || continue
    name=$app key=host portkey=port path=/${app}/
    [[ $app == netronome ]] && name=Netronome
    [[ $app == shinkro ]] && key=Host portkey=Port
    [[ $app == autobrr ]] && path=/
    for u in $(_get_user_list); do
        conf=/home/${u}/.config/${app}/config.toml
        _as_user "$u" grep -qsx "${key} = \"127.0.0.1\"" "$conf" || continue
        if _rewrite_file "$u" "$conf" sed -e "s|^${key} = \"127\.0\.0\.1\"$|${key} = \"0.0.0.0\"|" -e 's|^baseUrl = "/autobrr/"$|baseUrl = "/"|'; then
            systemctl try-restart "${app}@${u}"
            _now_open "$name of $u" "http://<your server>:$(_user_conf_port "$u" "$conf" "$portkey")${path}"
        else
            echo_warn "$name of $u still only listens on 127.0.0.1 (see $log)"
        fi
    done
done

# Jellyfin at the same path on its own HTTPS port, once its first-run wizard is done: whoever finishes it is admin.
# nginx's 127.0.0.1 is no longer one of its known proxies
if [[ -f /install/.jellyfin.lock ]] && grep -q '<string>127\.0\.0\.1</string>' /etc/jellyfin/network.xml; then
    #shellcheck source=sources/functions/jellyfin
    . /etc/swizzin/sources/functions/jellyfin
    if systemctl -q is-active jellyfin && jellyfin_finish_wizard; then
        # it writes its config when it stops
        systemctl -q stop jellyfin
        sed -z -i -e 's|<LocalNetworkAddresses>\s*<string>127\.0\.0\.1</string>\s*</LocalNetworkAddresses>|<LocalNetworkAddresses />|' \
            -e 's|\(<KnownProxies>\(\s*<string>[^<]*</string>\)*\)\s*<string>127\.0\.0\.1</string>|\1|' -e 's|<KnownProxies>\s*</KnownProxies>|<KnownProxies />|' /etc/jellyfin/network.xml
        systemctl -q start jellyfin
        base=$(xml_value BaseUrl 2> /dev/null < /etc/jellyfin/network.xml)
        echo_warn "Jellyfin is now on https://<your server>:8920${base}/, open to the network with a self-signed certificate and its own login. It also answers on http://<your server>:8096${base}/, plain HTTP: a password sent there crosses the network unencrypted, use the HTTPS address"
    else
        echo_warn "Jellyfin stays on 127.0.0.1: it is stopped or its first-run wizard is not done. Start it, finish the wizard through an SSH tunnel (ssh -L 8920:127.0.0.1:8920 <user>@<your server>), then put <LocalNetworkAddresses /> back in /etc/jellyfin/network.xml and restart it"
    fi
fi

# Emby open again to other machines on its own port, with its own login. The master stays hidden from its login screens:
# its name is typed, as behind nginx
if [[ -f /install/.emby.lock ]] && grep -qs '<EnableRemoteAccess>false</EnableRemoteAccess>' /var/lib/emby/config/system.xml; then
    #shellcheck source=sources/functions/emby
    . /etc/swizzin/sources/functions/emby
    if emby_remote_filter on; then
        _now_open Emby "http://<your server>:8096/emby/"
    else
        echo_warn "Emby still refuses every machine but this server: it is stopped or it refused the master's swizzin password. Start it, open it through an SSH tunnel (ssh -L 8096:127.0.0.1:8096 <user>@<your server>, then http://127.0.0.1:8096/emby/), and in its Network settings turn on \"Allow remote connections to this Emby Server\" and empty \"LAN networks\""
    fi
fi

# Webmin back at the root of its own HTTPS port: it has its own login, an account with sudo
if [[ -f /install/.webmin.lock ]] && grep -qx 'bind=127.0.0.1' /etc/webmin/miniserv.conf; then
    sed -i -e '/^bind=127\.0\.0\.1$/d' -e '/^sockets=$/d' /etc/webmin/miniserv.conf
    sed -i -e '/^webprefix=\/webmin$/d' -e '/^webprefixnoredir=1$/d' /etc/webmin/config
    systemctl try-restart webmin
    echo_warn "Webmin is now on https://<your server>:10000/, open to the network with a self-signed certificate and its own login (any account with sudo)"
fi

# Syncthing back on its own port, open to the network, once its web page has a login: the master's, since its install.
# A running Syncthing would write back its own copy of the config
if [[ -f /install/.syncthing.lock ]]; then
    #shellcheck source=sources/functions/syncthing
    . /etc/swizzin/sources/functions/syncthing
    if syncthing_has_login "$master"; then
        syncthing_gui_address "$master" 127.0.0.1 0.0.0.0
        case $? in
            0) _now_open Syncthing "http://<your server>:8384/" ;;
            1) echo_warn "Syncthing still only listens on 127.0.0.1 (see $log)" ;;
            *) ;;
        esac
    else
        echo_warn "Syncthing's web page has no login, so it stays on 127.0.0.1: set one in its Settings > GUI through an SSH tunnel (ssh -L 8384:127.0.0.1:8384 <user>@<your server>), then its GUI listen address to 0.0.0.0:8384"
    fi
fi

# Flood back at the root of its own port, once each user made their account: the first visitor creates it
if [[ -f /install/.flood.lock ]]; then
    #shellcheck source=sources/functions/flood
    . /etc/swizzin/sources/functions/flood
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    flood_listen_no_nginx
fi
unset masterpass

rm /install/.nginx.lock

#!/bin/bash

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
elif recorded=$(swizdb get nginx/packages 2> /dev/null) && [[ " $recorded " != *" php-common "* ]]; then
    echo_warn "PHP stays: the server had it before nginx"
elif [[ -n $php_dependants ]]; then
    echo_warn "PHP stays, removing it would also remove: ${php_dependants//$'\n'/ }"
else
    apt_remove php php-cli php-fpm php-dev php-xml php-curl php-xmlrpc php-json php-opcache
    apt_remove --purge 'php-*'
    rm -rf /etc/php
    swizdb clear nginx/packages > /dev/null 2>&1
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
    _download_listing_drop rindex torrents/rtorrent
    rutorrent_geoip_remove
fi

rm -rf /etc/nginx
# acme.sh would go on renewing into /etc/nginx/ssl and fail each time. After the apt removal, which can stop this
# script with nginx still there. This also drops the post-hooks of vsftpd and ZNC. box install letsencrypt after
# box install nginx asks for the certificate again
le_uninstall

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
rm -f /install/.rutorrent.tag /install/.rutorrent.account.foreign
[[ -f /install/.rutorrent.lock ]] && echo_warn "ruTorrent needs nginx and was removed with it: run box install rutorrent after box install nginx to get it back"
if [[ -n $rutorrent_gone ]]; then rm_if_exists "/srv/rutorrent"; fi
rm_if_exists "/install/.rutorrent.lock"

# share.php and stream.php are ruTorrent's
rm_if_exists "/srv/fancyindex/flat-theme"
rm -f /srv/fancyindex/share.php /srv/fancyindex/stream.php
rmdir --ignore-fail-on-non-empty /srv/fancyindex 2> /dev/null

# Organizr needs nginx and goes with it; its files (config and database included) stay out of /srv, which a later
# box install nginx serves to anyone without a password
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
organizr_f2b_remove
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
php_app_pool_remove organizr
rm_if_exists "/install/.organizr.lock"

# LibreSpeed needs nginx and goes with it, as ruTorrent does: it keeps no data. .new and .old are left by an interrupted
# upgrade
if [[ -f /install/.librespeed.lock ]]; then
    rm -rf /srv/librespeed /srv/librespeed.new /srv/librespeed.old
    rm -f /install/.librespeed.lock
    php_app_pool_remove librespeed
    echo_warn "LibreSpeed needs nginx and was removed with it: run box install librespeed after box install nginx to get it back"
fi

master=$(_get_master_username)
# only nginx reaches these: they are on a socket, or some of their pages ask for no login
declare -A nginx_only=([dispatcharr]=Dispatcharr [maintainerr]=Maintainerr [netdata]=Netdata [seerr]=Seerr
    [swizdash]=swizdash [transfersh]=transfer.sh)
# those whose block is still below
not_moved=(transmission deluge nzbget shellinabox filebrowserquantum kavita komga navidrome ombi jackett tautulli requestrr
    btsync listenarr superstation uptimekuma notifiarr sportarr jfago sonarr radarr lidarr prowlarr bazarr calibrecs medusa
    sickchill sickgear mylar nzbhydra sabnzbd calibreweb lounge autobrr netronome qui shinkro jellyfin emby webmin syncthing
    flood)
# each of the others puts itself back on its own port, once it has a login, with its <app>_off_nginx in sources/functions,
# in a subshell: none stops the others
for app in $(_get_installed_apps); do
    [[ " ${not_moved[*]} " != *" $app "* ]] || continue
    if [[ -n ${nginx_only[$app]} ]]; then
        echo_warn "${nginx_only[$app]} cannot be reached without nginx: install nginx again, or remove ${nginx_only[$app]}"
        continue
    fi
    helper=$(grep -lsF "function ${app}_off_nginx()" /etc/swizzin/sources/functions/*) || continue
    # shellcheck source=/dev/null # found by its content
    (. "$helper" && "${app}_off_nginx") || echo_warn "${app} may not be back on its own port (see $log)"
done

# Without nginx, Transmission's own port is the only way in again
if [[ -f /install/.transmission.lock ]]; then
    #shellcheck source=sources/functions/transmission
    . /etc/swizzin/sources/functions/transmission
    for u in $(_get_user_list); do
        [[ -f /home/${u}/.config/transmission-daemon/settings.json ]] || continue
        transmission_rpc_is_local "$u" || continue
        p=$(_as_user "$u" jq -r '(.["rpc-port"] // .rpc_port) | numbers' "/home/${u}/.config/transmission-daemon/settings.json")
        if ! transmission_has_login "$u"; then
            _stays_closed "Transmission of $u" "$p"
        elif while_stopped "transmission@$u" transmission_rpc_local "$u" 0.0.0.0; then
            _now_open "Transmission of $u" "http://<your server>:${p}/transmission/web/"
        else
            echo_warn "Transmission of $u still only listens on 127.0.0.1 (see $log)"
        fi
    done
fi

# Same for Deluge's web interface, back to its install defaults without nginx
if [[ -f /install/.deluge.lock ]]; then
    #shellcheck source=sources/functions/deluge
    . /etc/swizzin/sources/functions/deluge
    for u in $(_get_user_list); do
        [[ -f /home/${u}/.config/deluge/web.conf ]] || continue
        [[ $(deluge_web_interface "$u") == 127.0.0.1 ]] || continue
        p=$(_as_user "$u" grep -m1 -oP '"port":\s*\K[0-9]+' "/home/${u}/.config/deluge/web.conf")
        if while_stopped "deluge-web@$u" deluge_web_listen "$u" 0.0.0.0 true; then
            echo_warn "Deluge web interface of $u is now on https://<your server>:${p}, open to the network with a self-signed certificate and its own password"
        else
            echo_warn "Deluge web interface of $u still only listens on 127.0.0.1 (see $log)"
        fi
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
        _reopen "NZBGet of $u" "http://<your server>:$(_as_user "$u" sed -n 's/^ControlPort=\([0-9]*\)$/\1/p' "$conf")" "nzbget@$u" "$u" "$conf" \
            sed -e 's/^ControlIP=127\.0\.0\.1$/ControlIP=0.0.0.0/' -e 's/^SecureControl=no$/SecureControl=yes/'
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

# FileBrowser Quantum back on its own port at the root, open to the network, unless its login was turned off (noauth)
if [[ -f /install/.filebrowserquantum.lock ]]; then
    #shellcheck source=sources/functions/filebrowserquantum
    . /etc/swizzin/sources/functions/filebrowserquantum
    conf=$(_fbq_config)
    if ! _as_user "$master" grep -qE '^\s+noauth:\s*true' "$conf"; then
        _reopen "FileBrowser Quantum" "http://<your server>:$(_as_user "$master" sed -n 's/^  port: \([0-9]*\)$/\1/p' "$conf")" filebrowserquantum "$master" "$conf" \
            sed -e 's|^  listen: .*|  listen: 0.0.0.0|' -e 's|^  baseURL: .*|  baseURL: /|' \
            -e '/^  trustProxyHeaders: /d' -e '/^  trustedProxies:$/,/^\S\|^  \S/{/^  trustedProxies:$/d;/^    - /d}'
    else
        _stays_closed "FileBrowser Quantum" "$(_as_user "$master" sed -n 's/^  port: \([0-9]*\)$/\1/p' "$conf")"
    fi
fi

# Kavita, Komga, Navidrome and Ombi back on their own port at the root, open to the network once they have an admin
if [[ -f /install/.kavita.lock ]]; then
    #shellcheck source=sources/functions/kavita
    . /etc/swizzin/sources/functions/kavita
    if [[ -f $kavita_dir/config/.swizzin-open ]]; then
        _reopen Kavita "http://<your server>:$(kavita_port)" kavita "$master" "$kavita_settings" jq '.IpAddresses = "" | .BaseUrl = "/"'
    else
        nginx_rewrite_stopped kavita "$master" "$kavita_settings" "Could not move Kavita to the root of its own port" jq '.IpAddresses = "127.0.0.1" | .BaseUrl = "/"'
        echo_warn "Kavita has no admin yet, so it stays on 127.0.0.1: run box upgrade kavita to make the master its admin and open it"
    fi
fi
if [[ -f /install/.komga.lock ]]; then
    #shellcheck source=sources/functions/komga
    . /etc/swizzin/sources/functions/komga
    conf=$(_komga_config)/application.yml
    edit=(sed -e 's|^    context-path: .*|    context-path: /|')
    if [[ -f $(_komga_config)/.swizzin-open ]]; then
        _reopen Komga "http://<your server>:$(_as_user "$master" sed -n 's/^  port: \([0-9]*\)$/\1/p' "$conf")" komga "$master" "$conf" \
            "${edit[@]}" -e 's|^  address: .*|  address: 0.0.0.0|'
    else
        nginx_rewrite_stopped komga "$master" "$conf" "Could not move Komga to the root of its own port" "${edit[@]}" -e 's|^  address: .*|  address: 127.0.0.1|'
        echo_warn "Komga is not claimed yet, so it stays on 127.0.0.1: run box upgrade komga to claim it for the master and open it"
    fi
fi
if [[ -f /install/.navidrome.lock ]]; then
    #shellcheck source=sources/functions/navidrome
    . /etc/swizzin/sources/functions/navidrome
    conf=$(navidrome_dir)/navidrome.toml
    _reopen Navidrome "http://<your server>:$(_as_user "$master" sed -rn 's|^Port = "(.*)"|\1|p' "$conf")" navidrome "$master" "$conf" \
        sed -e 's|^Address = .*|Address = "0.0.0.0"|' -e 's|^BaseUrl = .*|BaseUrl = ""|'
fi
if [[ -f /install/.ombi.lock ]]; then
    #shellcheck source=sources/functions/ombi
    . /etc/swizzin/sources/functions/ombi
    if ombi_listen 0.0.0.0; then
        _now_open Ombi "http://<your server>:3000"
    else
        echo_warn "Could not write Ombi's address: it still only listens on 127.0.0.1"
    fi
fi

# Jackett back on every address, once it has its own admin password
if [[ -f /install/.jackett.lock ]]; then
    #shellcheck source=sources/functions/jackett
    . /etc/swizzin/sources/functions/jackett
    if runuser -u "$master" -- jq -e '(.AdminPassword // "") != ""' "$(jackett_config)" > /dev/null; then
        _reopen Jackett "http://<your server>:9117/jackett/" "jackett@$master" "$master" "$(jackett_config)" jq '.AllowExternal = true'
    else
        echo_warn "Jackett has no admin password, so it stays on 127.0.0.1: set one in its dashboard (port 9117 through an SSH tunnel), then run box install nginx and box remove nginx again"
    fi
fi

# Tautulli back on its own port at the root, open to the network once it has its own login
if [[ -f /install/.tautulli.lock ]]; then
    #shellcheck source=sources/functions/tautulli
    . /etc/swizzin/sources/functions/tautulli
    if [[ -n $(tautulli_username) ]]; then
        _reopen Tautulli "http://<your server>:8181" tautulli tautulli "$tautulli_config" "${tautulli_open[@]}"
    else
        echo_warn "Tautulli has no login, so it stays on 127.0.0.1: set one in its Settings > Web Interface (port 8181 through an SSH tunnel), then run box install nginx and box remove nginx again"
    fi
fi

# Requestrr back on its own port at the root, open to the network, unless its login was turned off
if [[ -f /install/.requestrr.lock ]]; then
    #shellcheck source=sources/functions/requestrr
    . /etc/swizzin/sources/functions/requestrr
    if requestrr_has_login; then
        _reopen Requestrr "http://<your server>:$(requestrr_port)" requestrr root "$requestrr_unit" \
            sed -e 's|^Environment=Kestrel__Endpoints__Http__Url=http://127\.0\.0\.1:|Environment=Kestrel__Endpoints__Http__Url=http://0.0.0.0:|' \
            -e 's|^Environment=REQUESTRR_BASE_URL=.*|Environment=REQUESTRR_BASE_URL=/|'
    else
        _stays_closed Requestrr "$(requestrr_port)"
    fi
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

# Listenarr back on its own port, open to the network, unless its login was turned off
if [[ -f /install/.listenarr.lock ]]; then
    #shellcheck source=sources/functions/listenarr
    . /etc/swizzin/sources/functions/listenarr
    if listenarr_has_login; then
        _reopen Listenarr "http://<your server>:$(listenarr_port)" listenarr root "$listenarr_unit" \
            sed 's|^Environment=ASPNETCORE_URLS=http://127\.0\.0\.1:|Environment=ASPNETCORE_URLS=http://0.0.0.0:|'
    else
        _stays_closed Listenarr "$(listenarr_port)"
    fi
fi

# Superstation back on its own port, open to the network: it has its own site password
if [[ -f /install/.superstation.lock ]]; then
    #shellcheck source=sources/functions/superstation
    . /etc/swizzin/sources/functions/superstation
    _reopen Superstation "http://<your server>:$(superstation_port)" superstation root "$superstation_unit" \
        sed -e 's/^Environment=HOST=.*/Environment=HOST=0.0.0.0/' -e 's/^Environment=TRUST_PROXY=.*/Environment=TRUST_PROXY=0/'
fi

# Uptime Kuma back on its own port, open to the network, unless its login was turned off ("Disable Auth")
if [[ -f /install/.uptimekuma.lock ]]; then
    #shellcheck source=sources/functions/uptimekuma
    . /etc/swizzin/sources/functions/uptimekuma
    if uptimekuma_has_login; then
        _reopen "Uptime Kuma" "http://<your server>:$(uptimekuma_port)" uptimekuma root "$uptimekuma_unit" \
            sed 's/^Environment=UPTIME_KUMA_HOST=.*/Environment=UPTIME_KUMA_HOST=0.0.0.0/'
    else
        _stays_closed "Uptime Kuma" "$(uptimekuma_port)"
    fi
fi

# Notifiarr back on its own port, open to the network: it has its own login
if [[ -f /install/.notifiarr.lock ]]; then
    #shellcheck source=sources/functions/notifiarr
    . /etc/swizzin/sources/functions/notifiarr
    _reopen Notifiarr "http://<your server>:$(notifiarr_port)/notifiarr/" notifiarr root "$notifiarr_unit" \
        sed 's/^Environment=DN_BIND_ADDR=[^:]*:/Environment=DN_BIND_ADDR=0.0.0.0:/'
fi

# Sportarr back on its own port at the root, open to the network, unless its login was turned off: it asks for the master's
# login itself, not on every path
if [[ -f /install/.sportarr.lock ]]; then
    #shellcheck source=sources/functions/sportarr
    . /etc/swizzin/sources/functions/sportarr
    if [[ $(sportarr_login_method) =~ ^(Forms|Basic)$ ]]; then
        sportarr_listen '*' '' && sportarr_warn_no_nginx
    else
        _stays_closed Sportarr "$(sportarr_port)"
    fi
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
        _now_open jfa-go "http://<your server>:8056/jfa-go/"
    else
        echo_warn "jfa-go stays on 127.0.0.1: finish its setup on http://localhost:8056 through an SSH tunnel (ssh -L 8056:127.0.0.1:8056 <user>@<your server>), then open it to the network with rm ${jfago_nginx_dropin} && systemctl daemon-reload && systemctl restart jfago"
    fi
fi

# The apps below back on every address, at the same path, once they have a login of their own: the master's is given
# to those that have none. Otherwise they stay on 127.0.0.1, out of reach
masterpass=$(_get_user_password "$master")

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
        if url=$(servarr_api "$app"); then
            url=${url% *}
            url=${url/127.0.0.1/<your server>}/
        else
            url="the port set in ${xml}"
        fi
        _reopen "${app^}" "$url" "$app" "$master" "$xml" sed 's#<BindAddress>127.0.0.1</BindAddress>#<BindAddress>*</BindAddress>#'
    else
        echo_warn "${app^} has no login of its own, so it stays on 127.0.0.1: set one in its Settings > General (through an SSH tunnel), then BindAddress to * in ${xml}"
    fi
done

if [[ -f /install/.bazarr.lock ]]; then
    #shellcheck source=sources/functions/bazarr
    . /etc/swizzin/sources/functions/bazarr
    bazarr_has_login || bazarr_set_login "$master" "$masterpass" own
    if bazarr_has_login; then
        _reopen Bazarr "http://<your server>:6767/bazarr/" bazarr "$(stat -c %U /opt/bazarr)" "$bazarr_config" sed '/^general:$/,/^[^ ]/ s|^  ip: .*|  ip: 0.0.0.0|'
    else
        echo_warn "Bazarr has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
fi

if [[ -f /install/.calibrecs.lock ]]; then
    if grep -q '^ExecStart=.* --enable-auth' /etc/systemd/system/calibrecs.service; then
        _reopen "The Calibre content server" "http://<your server>:8089/" calibrecs root /etc/systemd/system/calibrecs.service \
            sed -E '/ExecStart=/ s/ --listen-on 127\.0\.0\.1 --url-prefix \/calibrecs( --auth-mode basic)?//g'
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
        _reopen "${app^}" "http://<your server>:8081/${app}/" "$app" "$(stat -c %U "/opt/$app")" "/opt/$app/config.ini" sed 's/^\([[:space:]]*web_host = \).*/\10.0.0.0/'
    else
        echo_warn "${app^} has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
done

if [[ -f /install/.mylar.lock ]]; then
    #shellcheck source=sources/functions/mylar
    . /etc/swizzin/sources/functions/mylar
    mylar_has_login "$master" || mylar_set_login "$master" "$masterpass" own
    if mylar_has_login "$master"; then
        _reopen Mylar "http://<your server>:$(mylar_port "$master")/mylar/" mylar "$master" "/home/${master}/.config/mylar/config.ini" sed 's/^http_host = .*/http_host = 0.0.0.0/'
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
        _reopen NZBHydra "http://<your server>:5076/nzbhydra/" nzbhydra "$master" "$(nzbhydra_config "$master")" sed 's/^\( *host: \)"\?127\.0\.0\.1"\?$/\1"0.0.0.0"/'
    else
        echo_warn "NZBHydra has no login of its own, so it stays on 127.0.0.1: turn it on in its Config > Authorization (through an SSH tunnel), then set host to 0.0.0.0 in $(nzbhydra_config "$master")"
    fi
fi

# SABnzbd has had its password since its install, unless the master emptied it
if [[ -f /install/.sabnzbd.lock ]]; then
    #shellcheck source=sources/functions/sabnzbd
    . /etc/swizzin/sources/functions/sabnzbd
    if sabnzbd_has_login "$master"; then
        _reopen SABnzbd "http://<your server>:65080/sabnzbd/" sabnzbd "$master" "/home/${master}/.config/sabnzbd/sabnzbd.ini" sed 's/^host = 127\.0\.0\.1$/host = 0.0.0.0/'
    else
        _stays_closed SABnzbd "65080"
    fi
fi

# calibre-web has had its admin login since its install, unless it still has the default password
if [[ -f /install/.calibreweb.lock ]] && grep -q '^ExecStart=.* -i 127\.0\.0\.1' /etc/systemd/system/calibreweb.service; then
    #shellcheck source=sources/functions/calibreweb
    . /etc/swizzin/sources/functions/calibreweb
    # only on a sure answer: calibre-web creates app.db with admin123 when it starts without one
    cw_state=$(calibreweb_admin_state)
    if [[ $cw_state =~ ^(changed|renamed)$ ]]; then
        _reopen calibre-web "http://<your server>:8083/" calibreweb root /etc/systemd/system/calibreweb.service sed '/^ExecStart=/ s/ -i 127\.0\.0\.1//g'
    elif [[ $cw_state == default ]]; then
        echo_warn "calibre-web's admin still has the default password admin123, so it stays on 127.0.0.1: change it in calibre-web's settings (port 8083 through an SSH tunnel), then remove -i 127.0.0.1 from ExecStart in /etc/systemd/system/calibreweb.service and run systemctl daemon-reload && systemctl restart calibreweb"
    else
        echo_warn "Could not check calibre-web's admin password (see $log), so it stays on 127.0.0.1: once admin123 no longer logs in, remove -i 127.0.0.1 from ExecStart in /etc/systemd/system/calibreweb.service, then run systemctl daemon-reload && systemctl restart calibreweb"
    fi
fi

# The Lounge has its own login, the master's
if [[ -f /install/.lounge.lock ]] && _as_user lounge grep -qs 'host: "127.0.0.1",' /opt/lounge/.thelounge/config.js; then
    _reopen "The Lounge" "http://<your server>:9000/" lounge lounge /opt/lounge/.thelounge/config.js \
        sed -e 's/host: "127\.0\.0\.1",/host: undefined,/' -e 's/reverseProxy: true,/reverseProxy: false,/'
fi

# Each user's autobrr and qui, and the master's Netronome and shinkro, have had their login since their install
for app in autobrr netronome qui shinkro; do
    [[ -f /install/.${app}.lock ]] || continue
    name=$app key=host portkey=port path=/${app}/
    [[ $app == netronome ]] && name=Netronome
    [[ $app == shinkro ]] && key=Host portkey=Port
    [[ $app == autobrr ]] && path=/
    peruser_open_filter "$app"
    for u in $(_get_user_list); do
        conf=/home/${u}/.config/${app}/config.toml
        _as_user "$u" grep -qsx "${key} = \"127.0.0.1\"" "$conf" || continue
        _reopen "$name of $u" "http://<your server>:$(_user_conf_port "$u" "$conf" "$portkey")${path}" "${app}@${u}" "$u" "$conf" "${peruser_open[@]}"
    done
done

# Jellyfin at the same path on its own HTTPS port, once its first-run wizard is done: whoever finishes it is admin.
# nginx's 127.0.0.1 is no longer one of its known proxies
if [[ -f /install/.jellyfin.lock ]] && grep -q '<string>127\.0\.0\.1</string>' /etc/jellyfin/network.xml; then
    #shellcheck source=sources/functions/jellyfin
    . /etc/swizzin/sources/functions/jellyfin
    if systemctl -q is-active jellyfin && jellyfin_finish_wizard; then
        base=$(xml_value BaseUrl 2> /dev/null < /etc/jellyfin/network.xml)
        nginx_rewrite_stopped jellyfin "$(stat -c %U /etc/jellyfin)" /etc/jellyfin/network.xml "Jellyfin still only listens on 127.0.0.1" \
            sed -z -e 's|<LocalNetworkAddresses>\s*<string>127\.0\.0\.1</string>\s*</LocalNetworkAddresses>|<LocalNetworkAddresses />|' \
            -e 's|\(<KnownProxies>\(\s*<string>[^<]*</string>\)*\)\s*<string>127\.0\.0\.1</string>|\1|' -e 's|<KnownProxies>\s*</KnownProxies>|<KnownProxies />|' &&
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

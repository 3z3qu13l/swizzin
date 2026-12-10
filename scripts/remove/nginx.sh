#!/bin/bash

systemctl stop -q nginx

# Nextcloud stays, out of reach without nginx, and no script of scripts/nginx writes its config: box install nginx puts
# this copy back
if [[ -f /install/.nextcloud.lock && -f /etc/nginx/apps/nextcloud.conf ]]; then
    cp -p /etc/nginx/apps/nextcloud.conf /root/nextcloud.nginx.conf
    echo_warn "Nextcloud cannot be reached without nginx. Its nginx config is kept in /root/nextcloud.nginx.conf, which box install nginx puts back. Or remove Nextcloud"
fi

# ssl-cert stays: cups and postgresql-common depend on it, vsftpd uses its certificate, and apt would remove
# what depends on it
nginx_dependants=$(apt_dependants nginx libnginx-mod-http-fancyindex | grep -vE '^(nginx|libnginx-mod-|python3-certbot-nginx$)')
[[ -n $nginx_dependants ]] && echo_warn "Removing nginx also removes: ${nginx_dependants//$'\n'/ }"
apt_remove nginx libnginx-mod-http-fancyindex
apt_remove --purge 'nginx-*'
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

rm -rf /etc/nginx

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
rm -f "$nginx_restart_dropin"
rmdir --ignore-fail-on-non-empty "${nginx_restart_dropin%/*}" 2> /dev/null
systemctl daemon-reload
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
rutorrent_remove_account
rtorrent_socket_acl_sync
rm_if_exists "/install/.rutorrent.nosymfollow.failed"
rm_if_exists "/install/.rutorrent.nginx-deny.failed"
rm -f /install/.rutorrent.nginx-php.failed /install/.rutorrent.tag /install/.rutorrent.account.foreign
# rm would empty the profiles through the mount
if rutorrent_profiles_unmount; then rm_if_exists "/srv/rutorrent"; else echo_warn "/srv/rutorrent/share/users is still mounted, /srv/rutorrent was kept"; fi
rm_if_exists "/install/.rutorrent.lock"

# share.php is ruTorrent's
rm_if_exists "/srv/fancyindex/flat-theme"
rm -f /srv/fancyindex/share.php
rmdir --ignore-fail-on-non-empty /srv/fancyindex 2> /dev/null
rm_if_exists "/srv/panel"
rm_if_exists "/etc/cron.d/set_interface"

# Organizr needs nginx and goes with it; its files (config and database included) stay out of /srv, which a later
# box install nginx serves to anyone without a password
if [[ -d /srv/organizr || -d /srv/organizr_db ]]; then
    install -d -m 700 /root/organizr-saved
    for d in /srv/organizr /srv/organizr_db; do
        [[ -d $d ]] && mv "$d" /root/organizr-saved/
    done
    echo_warn "Organizr was removed with nginx: its files, settings and database included, are in /root/organizr-saved (delete it if you do not need them)"
fi
rm_if_exists "/install/.organizr.lock"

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

# Each user's NZBGet back on its own port, open to the network, HTTPS too, as installed without nginx: it has its own
# password
if [[ -f /install/.nzbget.lock ]]; then
    #shellcheck source=sources/functions/nzbget
    . /etc/swizzin/sources/functions/nzbget
    for u in $(_get_user_list); do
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

# Netdata stays on 127.0.0.1: it has no login, so on its own port it would show the server's state to anyone
if [[ -f /install/.netdata.lock ]]; then
    echo_warn "Netdata cannot be reached without nginx: install nginx again, or remove Netdata"
fi

# Dispatcharr stays on 127.0.0.1: its interface, WebSockets and static files share one address only through nginx
if [[ -f /install/.dispatcharr.lock ]]; then
    echo_warn "Dispatcharr cannot be reached without nginx: install nginx again, or remove Dispatcharr"
fi

# The panel keeps running on 127.0.0.1 with its sudo rules: box install nginx puts it back behind the site
if [[ -f /install/.panel.lock ]]; then
    echo_warn "The panel cannot be reached without nginx: install nginx again, or remove the panel"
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
        echo_warn "Kavita is now on http://<your server>:$(jq -r '.Port' "$kavita_settings"), plain HTTP: passwords cross the network unencrypted"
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
    ip=127.0.0.1
    [[ -f $(navidrome_dir)/.swizzin-open ]] && ip=0.0.0.0
    runuser -u "$(_get_master_username)" -- sed -ri -e "s|^Address = .*|Address = \"$ip\"|" -e 's|^BaseUrl = .*|BaseUrl = ""|' "$(navidrome_dir)/navidrome.toml"
    systemctl try-restart navidrome
    if [[ $ip == 0.0.0.0 ]]; then
        echo_warn "Navidrome is now on http://<your server>:$(_as_user "$(_get_master_username)" sed -rn 's|^Port = "(.*)"|\1|p' "$(navidrome_dir)/navidrome.toml"), plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Navidrome has no admin yet, so it stays on 127.0.0.1: run box update to make the master its admin and open it"
    fi
fi
if [[ -f /install/.ombi.lock ]]; then
    #shellcheck source=sources/functions/ombi
    . /etc/swizzin/sources/functions/ombi
    ip=127.0.0.1
    swizdb get ombi/admin > /dev/null 2>&1 && ip=0.0.0.0
    ombi_listen "$ip"
    if [[ $ip == 0.0.0.0 ]]; then
        echo_warn "Ombi is now on http://<your server>:3000, plain HTTP: passwords cross the network unencrypted"
    else
        echo_warn "Ombi has no admin yet, so it stays on 127.0.0.1: run box update to make the master its admin and open it"
    fi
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
        echo_warn "Jackett has no admin password, so it stays on 127.0.0.1: run box update to give it the master's"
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
        echo_warn "Tautulli has no login, so it stays on 127.0.0.1: run box update to give it the master's"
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

# The apps below back on every address, at the same path, once they have a login of their own: the master's (or the
# owner's) is given to those that have none. Otherwise they stay on 127.0.0.1, out of reach
master=$(_get_master_username)
masterpass=$(_get_user_password "$master")
# _now_open <app> <url>: says where the app is now
_now_open() {
    echo_warn "${1} is now on ${2}, plain HTTP: passwords cross the network unencrypted"
}

#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
for app in sonarr radarr lidarr prowlarr readarr; do
    [[ -f /install/.${app}.lock ]] || continue
    owner=$(servarr_owner "$app")
    xml=/home/${owner}/.config/${app^}/config.xml
    # its owner's login, the one it gets without nginx, in place of none or of the master's that nginx asked
    if [[ $app != readarr ]] && { [[ $(servarr_login_method "$app") == None ]] ||
        { [[ $owner != "$master" ]] && servarr_login_is "$app" "$master"; }; }; then
        servarr_login_on "$app" "$owner" "$(_get_user_password "$owner")" ||
            echo_warn "${app^} could not get the login of ${owner}, its owner (see $log)"
    fi
    if [[ $(servarr_login_method "$app") =~ ^(Forms|Basic)$ ]]; then
        active=$(systemctl is-active "$app")
        # it writes config.xml when it stops
        [[ $active == active ]] && systemctl stop "$app"
        (cd / && runuser -u "$owner" -- sed -i 's#<BindAddress>127.0.0.1</BindAddress>#<BindAddress>*</BindAddress>#' "$xml")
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
        sed -E -i '/ExecStart=/ s/ --listen-on 127\.0\.0\.1 --url-prefix \/calibrecs( --enable-local-write| --auth-mode basic)?//g' /etc/systemd/system/calibrecs.service
        systemctl daemon-reload
        systemctl try-restart calibrecs
        _now_open "The Calibre content server" "http://<your server>:8089/"
    else
        echo_warn "The Calibre content server has no login, so it stays on 127.0.0.1: run box update to give it one"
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
    owner=$(swizdb get mylar/owner)
    mylar_has_login "$owner" || mylar_set_login "$owner" "$(_get_user_password "$owner")" own
    if mylar_has_login "$owner"; then
        active=$(systemctl is-active mylar)
        [[ $active == active ]] && systemctl stop mylar
        (cd / && runuser -u "$owner" -- sed -i 's/^http_host = .*/http_host = 0.0.0.0/' "/home/${owner}/.config/mylar/config.ini")
        [[ $active == active ]] && systemctl start mylar
        _now_open Mylar "http://<your server>:$(mylar_port "$owner")/mylar/"
    else
        echo_warn "Mylar has no login of its own, so it stays on 127.0.0.1 (see $log)"
    fi
fi

if [[ -f /install/.nzbhydra.lock ]]; then
    #shellcheck source=sources/functions/nzbhydra
    . /etc/swizzin/sources/functions/nzbhydra
    # given only where NZBHydra has no account yet, as box update does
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
unset masterpass

rm /install/.nginx.lock

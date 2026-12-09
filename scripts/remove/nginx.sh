#!/bin/bash

systemctl stop -q nginx

# ssl-cert stays: cups and postgresql-common depend on it, vsftpd uses its certificate, and apt would remove
# what depends on it
nginx_dependants=$(apt_dependants nginx libnginx-mod-http-fancyindex | grep -vE '^(nginx|libnginx-mod-|python3-certbot-nginx$)')
[[ -n $nginx_dependants ]] && echo_warn "Removing nginx also removes: ${nginx_dependants//$'\n'/ }"
apt_remove nginx libnginx-mod-http-fancyindex
apt_remove --purge 'nginx-*'
# apt would also remove every package that depends on PHP (php-common is under all of them); pkg-php-tools and
# dh-php come with php-dev, a recommends of it
php_dependants=$(apt_dependants php-common | grep -vE '^(php([0-9.]+)?(-|$)|pkg-php-tools$|dh-php$)')
if [[ -n $php_dependants ]]; then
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
rm_if_exists "/srv/panel"
rm_if_exists "/etc/sudoers.d/panel"
rm_if_exists "/etc/cron.d/set_interface"

# rm_if_exists "/srv/organizr"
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
        transmission_rpc_local "$u" 0.0.0.0 || echo_warn "Transmission of $u still only listens on 127.0.0.1"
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
        deluge_web_listen "$u" 0.0.0.0 true || echo_warn "Deluge web interface of $u still only listens on 127.0.0.1"
        if [[ $active == "active" ]]; then systemctl start deluge-web@"$u"; fi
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

# Seerr stays on 127.0.0.1: without nginx, nothing would guard its setup page, and Plex tokens and passwords would cross the network unencrypted
if [[ -f /install/.seerr.lock ]]; then
    echo_warn "Seerr cannot be reached without nginx: install nginx again, or remove Seerr"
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
    systemctl stop kavita
    _kavita_set ".IpAddresses = \"$ip\" | .BaseUrl = \"/\""
    systemctl start kavita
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
    systemctl stop komga
    sed -i -e "s|^  address: .*|  address: $ip|" -e 's|^    context-path: .*|    context-path: /|' "$config/application.yml"
    systemctl start komga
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
    [[ $ip == 0.0.0.0 ]] && echo_warn "Navidrome is now on http://<your server>:$(sed -rn 's|^Port = "(.*)"|\1|p' "$(navidrome_dir)/navidrome.toml"), plain HTTP: passwords cross the network unencrypted"
fi
if [[ -f /install/.ombi.lock ]]; then
    #shellcheck source=sources/functions/ombi
    . /etc/swizzin/sources/functions/ombi
    ip=127.0.0.1
    swizdb get ombi/admin > /dev/null 2>&1 && ip=0.0.0.0
    ombi_listen "$ip"
    [[ $ip == 0.0.0.0 ]] && echo_warn "Ombi is now on http://<your server>:3000, plain HTTP: passwords cross the network unencrypted"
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

rm /install/.nginx.lock

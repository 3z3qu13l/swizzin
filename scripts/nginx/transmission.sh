#!/bin/bash
# nginx setup for transmission
# by liara for swizzin
# copyright 2020 swizzin.ltd

mapfile -t users < <(_get_user_list)
#shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

_download_listing_conf tmsindex transmission.downloads transmission/downloads

# The login nginx asks goes on to each user's Transmission, whose RPC login (the user's) checks it: one prompt
nginx_app_conf /etc/nginx/apps/transmission.conf "Transmission" << TCONF || exit 1
location /transmission {
    return 301 /transmission/web/;
}

location /transmission/ {
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header Host \$http_host;
    proxy_set_header X-NginX-Proxy true;
    proxy_http_version 1.1;
    proxy_set_header Connection "";
    proxy_pass_header X-Transmission-Session-Id;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
    proxy_pass http://\$remote_user.transmission;
}
TCONF

for u in "${users[@]}"; do
    confpath="/home/${u}/.config/transmission-daemon/settings.json"
    # nginx is now the way in: the web interface no longer answers on every address. It saves its settings when it
    # stops: stopped only for a change
    if [[ -f $confpath ]] && ! transmission_rpc_is_local "$u"; then
        active=$(systemctl is-active "transmission@$u")
        echo_log_only "Service for $u was $active"
        if [[ $active == "active" ]]; then
            systemctl stop "transmission@${u}"
        fi

        # 0.3 s per turn: about 20 s
        tries=0
        while systemctl is-active transmission@"$u" > /dev/null; do
            ((++tries))
            if ((tries >= 67)); then
                echo_error "The service transmission@$u took too long to shut down. Aborting."
                exit 1
            fi
            sleep 0.3
        done

        transmission_rpc_local "$u" || echo_warn "Could not make the Transmission web interface of $u listen on 127.0.0.1 only"
        if [[ $active == "active" ]]; then
            systemctl start "transmission@${u}"
            echo_log_only "Activating service"
        fi
    fi
    # written each time: it follows a port changed since. Read as the user, who writes this file: a link must not
    # reach what only root reads, and anything but a number would be written into nginx's config
    RPCPORT=$(runuser -u "$u" -- jq -r '.["rpc-port"]' "$confpath")
    if ! _valid_port "$RPCPORT"; then
        echo_warn "The Transmission port of $u is not a number, its web interface is not set up"
    else
        cat > "$(_user_nginx_conf "$u" transmission)" << TDCONF
upstream ${u}.transmission {
    server 127.0.0.1:${RPCPORT};
}
TDCONF
    fi
done

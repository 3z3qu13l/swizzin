#!/bin/bash
# nginx setup for qbittorrent
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/qbittorrent
. /etc/swizzin/sources/functions/qbittorrent
mapfile -t users < <(_get_user_list)

_download_listing_conf qbtindex qbittorrent.downloads torrents/qbittorrent

nginx_app_conf /etc/nginx/apps/qbittorrent.conf "qBittorrent" << 'QBTN' || exit 1
location /qbt {
    return 301 /qbittorrent/;
}

location /qbittorrent/ {
    proxy_pass              http://$remote_user.qbittorrent;
    proxy_http_version      1.1;
    # qBittorrent 5.2+ accepts Basic auth: do not forward the dashboard's credentials to it
    proxy_set_header        Authorization           "";
    proxy_set_header        X-Forwarded-Host        $http_host;
    proxy_set_header        X-Forwarded-For         $remote_addr;
    auth_basic "What's the password?";

    auth_basic_user_file /etc/htpasswd;
    rewrite ^/qbittorrent/(.*) /$1 break;
    proxy_cookie_path / "/qbittorrent/; Secure";
}
QBTN

for user in "${users[@]}"; do
    port=$(qbittorrent_webui_setting "$user" Port)
    # the user can edit their config: only a port number goes into nginx
    if ! _valid_port "$port"; then
        echo_warn "qBittorrent of ${user} has no valid WebUI port, it is not added to nginx"
        continue
    fi
    cat > "/etc/nginx/conf.d/${user}.qbittorrent.conf" << QBTUC
upstream ${user}.qbittorrent {
  server 127.0.0.1:${port};
}
QBTUC
    if [[ $(qbittorrent_webui_setting "$user" Address) == "*" ]]; then
        active=$(systemctl is-active "qbittorrent@${user}")
        if [[ $active == "active" ]]; then
            systemctl stop "qbittorrent@${user}" >> "${log}" 2>&1
        fi
        runuser -u "${user}" -- sed -i -e 's|WebUI\\Address=.*|WebUI\\Address=127.0.0.1|g' -e '/^\[WebUI\]/,/^\[/ s|^Address=.*|Address=127.0.0.1|' "/home/${user}/.config/qBittorrent/qBittorrent.conf"
        if [[ $active == "active" ]]; then
            systemctl start "qbittorrent@${user}" >> "${log}" 2>&1
        fi
    fi
done

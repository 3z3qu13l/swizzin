#!/bin/bash
# netronome nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
users=($(_get_user_list))

cat > /etc/nginx/apps/netronome.conf << 'netronome'
location /netronome/ {
    proxy_pass              http://$remote_user.netronome;
    proxy_http_version      1.1;
    proxy_set_header        X-Forwarded-Host        $http_host;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
}
netronome

for user in ${users[@]}; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/netronome/config.toml" port) || {
        echo_warn "No valid netronome port in /home/${user}/.config/netronome/config.toml, netronome skipped for ${user}"
        continue
    }
    cat > /etc/nginx/conf.d/${user}.netronome.conf << netronomeUC
upstream ${user}.netronome {
  server 127.0.0.1:${port};
}
netronomeUC

    # change listening addr to 127.0.0.1
    before=$(nginx_sum "$user" "/home/${user}/.config/netronome/config.toml")
    _rewrite_file "$user" "/home/${user}/.config/netronome/config.toml" sed 's|host = "0.0.0.0"|host = "127.0.0.1"|g' ||
        echo_warn "Could not move netronome of ${user} to 127.0.0.1, it may still answer on its own port (see $log)"

    if [[ $(nginx_sum "$user" "/home/${user}/.config/netronome/config.toml") != "$before" ]]; then
        echo_log_only "Restarting netronome for ${user}"
        systemctl try-restart netronome@${user}
    fi

done

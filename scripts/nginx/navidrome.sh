#!/bin/bash
# navidrome nginx conf
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

user="$(_get_master_username)"
dir=$(navidrome_dir)
# the master's file: only a port number goes into nginx's config
if ! http_port=$(_user_conf_port "$user" "${dir}/navidrome.toml" Port); then
    echo_error "No valid Port in ${dir}/navidrome.toml: Navidrome's nginx config is not written"
    exit 1
fi

# restarted only when the address or base URL change
if ! grep -qx 'Address = "127.0.0.1"' "${dir}/navidrome.toml" || ! grep -qx 'BaseUrl = "/navidrome"' "${dir}/navidrome.toml"; then
    active=$(systemctl is-active navidrome)
    [[ $active == active ]] && systemctl stop -q navidrome
    runuser -u "$user" -- sed -r -i -e 's|Address = (.*)|Address = "127.0.0.1"|g' -e 's|BaseUrl = (.*)|BaseUrl = "/navidrome"|g' "${dir}/navidrome.toml"
    [[ $active == active ]] && systemctl -q start navidrome
fi

# the master's site password stays in front until Navidrome has an admin (navidrome_create_admin)
if [[ -f ${dir}/.swizzin-open ]]; then
    auth="auth_basic off;"
else
    auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.${user}; proxy_set_header Authorization \"\";"
fi

nginx_app_conf /etc/nginx/apps/navidrome.conf "Navidrome" <<- NGX || exit 1
    $(nginx_bare_redirect navidrome)

    location /navidrome {
        proxy_pass        http://127.0.0.1:${http_port}/navidrome;
        proxy_set_header Host \$proxy_host;
        proxy_set_header X-Forwarded-For \$remote_addr;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_redirect off;
        ${auth}
    }
NGX

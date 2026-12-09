#!/bin/bash
# navidrome nginx conf
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

user="$(_get_master_username)"
dir=$(navidrome_dir)
http_port="$(sed -rn 's|Port = "(.*)"|\1|p' "${dir}/navidrome.toml")" # default port used by navidrome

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
    auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};"
fi

cat > /etc/nginx/apps/navidrome.conf <<- NGX
    location /navidrome {
        proxy_pass        http://127.0.0.1:${http_port}/navidrome;
        proxy_set_header Host \$proxy_host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_redirect off;
        ${auth}
    }
NGX

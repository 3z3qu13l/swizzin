#!/bin/bash
# Nginx Configurator for nzbget
# Author: liara

#shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

users=($(cut -d: -f1 < /etc/htpasswd))
# Each user's NZBGet keeps its own random login (nzbget_new_login): other local accounts reach 127.0.0.1 directly.
# nginx sends it for the user who gave the site password, so the browser asks once. Root only: it holds the passwords.
# Named so that no user's conf.d/<user>.* matches it (box deluser deletes those)
auth_map=/etc/nginx/conf.d/0-nzbget-auth.conf

cat > /etc/nginx/apps/nzbget.conf << 'NRP'
location /nzbget {
  return 301 /nzbget/;
}

location /nzbget/ {
  include /etc/nginx/snippets/proxy.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;
  rewrite ^/nzbget/(.*) /$1 break;
  proxy_set_header Authorization $nzbget_auth;
  proxy_pass http://$remote_user.nzbget;
}
NRP

map_lines=()
for u in "${users[@]}"; do
    # a site user who has no NZBGet
    [[ -e /home/$u/nzbget/nzbget.conf ]] || continue
    before=$(nginx_sum "$u" "/home/$u/nzbget/nzbget.conf")
    # as the user: the config is in their home, a root sed or grep would follow a link they put there
    (cd / && runuser -u "$u" -- sed -i -e "s/SecureControl=yes/SecureControl=no/g" -e "s/ControlIP=0.0.0.0/ControlIP=127.0.0.1/g" /home/$u/nzbget/nzbget.conf)

    if pass=$(nzbget_password "$u"); then
        # map drops a leading \, which keeps a user named default or include from being read as a keyword
        map_lines+=("  \\${u} \"Basic $(printf '%s:%s' "$u" "$pass" | base64 -w0)\";")
    else
        echo_warn "NZBGet of ${u} has no ControlPassword: nginx passes the site login on to it instead"
    fi

    if [[ ! -f /etc/nginx/conf.d/${u}.nzbget.conf ]]; then
        NZBPORT=$(cd / && runuser -u "$u" -- grep ControlPort /home/$u/nzbget/nzbget.conf | cut -d= -f2)
        # the user can edit their config: only a port number goes into nginx
        if ! _valid_port "$NZBPORT"; then
            echo_warn "NZBGet of ${u} has no valid ControlPort, it is not added to nginx"
            continue
        fi
        cat > /etc/nginx/conf.d/${u}.nzbget.conf << NZBUPS
upstream $u.nzbget {
  server 127.0.0.1:$NZBPORT;
}
NZBUPS
    fi

    if [[ $(nginx_sum "$u" "/home/$u/nzbget/nzbget.conf") != "$before" ]]; then
        systemctl try-restart nzbget@$u
    fi
done
pass=''

install -m 600 /dev/null "$auth_map"
{
    echo 'map $remote_user $nzbget_auth {'
    # a user without a line: the browser's own login goes through, as before
    echo '  default $http_authorization;'
    printf '%s\n' "${map_lines[@]}"
    echo '}'
} > "$auth_map"

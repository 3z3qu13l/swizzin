#!/bin/bash
# Nginx Configurator for nzbget
# Author: liara

#shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

u=$(_get_master_username)
conf=/home/$u/nzbget/nzbget.conf
# NZBGet keeps its own random login (nzbget_new_login): other local accounts reach 127.0.0.1 directly. nginx sends
# it, so the browser asks for the site password only. Root only: it holds the password
auth=/etc/nginx/conf.d/0-nzbget-auth.conf

before=$(nginx_sum "$u" "$conf")
# as the master: the config is in their home, a root sed or grep would follow a link they put there
(cd / && runuser -u "$u" -- sed -i -e "s/SecureControl=yes/SecureControl=no/g" -e "s/ControlIP=0.0.0.0/ControlIP=127.0.0.1/g" "$conf")
# the master can edit their config: only a port number goes into nginx
if ! port=$(_user_conf_port "$u" "$conf" ControlPort); then
    echo_error "NZBGet has no valid ControlPort in ${conf}: its nginx config is not written"
    exit 1
fi
if ! pass=$(nzbget_password "$u"); then
    echo_error "NZBGet has no ControlPassword in ${conf}: its nginx config is not written"
    exit 1
fi

# the upstreams older installs wrote for each user's instance
rm -f /etc/nginx/conf.d/*.nzbget.conf
install -m 600 /dev/null "$auth"
# shellcheck disable=SC2016 # nginx variables, written as they are
printf 'map $remote_user $nzbget_auth {\n  default "Basic %s";\n}\n' "$(printf '%s:%s' "$u" "$pass" | base64 -w0)" > "$auth"
pass=''

nginx_app_conf /etc/nginx/apps/nzbget.conf "NZBGet" << NRP || exit 1
location /nzbget {
  return 301 /nzbget/;
}

location /nzbget/ {
  include /etc/nginx/snippets/proxy.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${u};
  rewrite ^/nzbget/(.*) /\$1 break;
  proxy_set_header Authorization \$nzbget_auth;
  proxy_pass http://127.0.0.1:${port};
}
NRP

if [[ $(nginx_sum "$u" "$conf") != "$before" ]]; then
    systemctl try-restart nzbget@"$u"
fi

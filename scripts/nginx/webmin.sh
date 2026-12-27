#! /bin/bash
# Webmin nginx installer
# flying_sausages for swizzin 2020
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/webmin
. /etc/swizzin/sources/functions/webmin

MASTER=$(_get_master_username)

grep -qx 'webprefix=/webmin' /etc/webmin/config || cat >> /etc/webmin/config << EOF
webprefix=/webmin
webprefixnoredir=1
EOF

grep -qx 'bind=127.0.0.1' /etc/webmin/miniserv.conf || cat >> /etc/webmin/miniserv.conf << EOF
bind=127.0.0.1
sockets=
EOF

# not a reload: its signal kills a Webmin that has just started
systemctl try-restart webmin

nginx_app_conf /etc/nginx/apps/webmin.conf "Webmin" << WEBC || exit 1
location /webmin/ {
    include /etc/nginx/snippets/proxy.conf;

    # Tell nginx that we want to proxy everything here to the local webmin server
    # Last slash is important
    proxy_pass $(webmin_url);
    proxy_redirect https://\$host /webmin;
    proxy_set_header Host \$host:\$server_port;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${MASTER};
    proxy_set_header Authorization "";
}
WEBC

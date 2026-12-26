#!/bin/bash
# Sportarr behind nginx: on 127.0.0.1 only, under /sportarr/, its API open to its API key

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

master=$(_get_master_username)
port=$(sportarr_port)
# an empty port would break nginx for every app
if [[ -z $port ]]; then
    echo_error "No port in $(_sportarr_datadir)/config.xml"
    exit 1
fi

sportarr_listen 127.0.0.1 /sportarr

# Its Basic login (the install's) checks the very login nginx asked, which then goes on to it: one prompt. With
# another login, nginx keeps it, on the API too: the browser sends the site password to every path under /sportarr/
noauth=$'\n    proxy_set_header Authorization "";'
[[ $(sportarr_login_method) != Basic ]] || noauth=
nginx_login_zone
nginx_app_conf /etc/nginx/apps/sportarr.conf "Sportarr" <<- NGX || exit 1
	$(nginx_bare_redirect sportarr)

	location ^~ /sportarr {
	    proxy_pass http://127.0.0.1:${port};
	    proxy_set_header Host \$host;
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Forwarded-Host \$host;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    proxy_redirect off;
	    proxy_http_version 1.1;
	    proxy_set_header Upgrade \$http_upgrade;
	    proxy_set_header Connection \$http_connection;

	    auth_basic "What's the password?";
	    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};${noauth}
	}

	# The API and its calendar feed (api/calendar.ics), with the app's API key instead of the site password
	location ^~ /sportarr/api/ {
	    auth_basic off;
	    proxy_pass http://127.0.0.1:${port};
	    # the client's own address, never one it sent (the nested locations below inherit it)
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Real-IP \$remote_addr;${noauth}

	    # its login page's, which takes the password in the body: fail2ban cannot tell a refused one (nginx_login_zone)
	    location ~* ^/sportarr/api/login {
	        $(nginx_login_limit login)
	        proxy_pass http://127.0.0.1:${port};
	    }

	    # Sportarr serves these without its API key (stream proxy, media server agents): the site password stays
	    location ~* ^/sportarr/api/(iptv/stream|v1/stream|metadata|images)/ {
	        auth_basic "What's the password?";
	        auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
	        proxy_pass http://127.0.0.1:${port};
	    }
	}
NGX

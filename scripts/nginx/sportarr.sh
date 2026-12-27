#!/bin/bash
# Sportarr behind nginx: on 127.0.0.1 only, under /sportarr/, its API open to its API key

#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

port=$(sportarr_port)
# an empty port would break nginx for every app
if [[ -z $port ]]; then
    echo_error "No port in $(_sportarr_datadir)/config.xml"
    exit 1
fi

sportarr_listen 127.0.0.1 /sportarr

noauth=$(servarr_noauth sportarr)
# with its login page, it never sees the site password the browser sends along: its 401s are no wrong password
access_log=
[[ -z $noauth ]] || access_log=$'\n'$(nginx_access_log | grep -v swizzin_refused)
nginx_login_zone
nginx_app_conf /etc/nginx/apps/sportarr.conf "Sportarr" <<- NGX || exit 1
	$(servarr_location sportarr "$port" "$noauth" "^~")

	# The API and its calendar feed (api/calendar.ics), with the app's API key instead of the site password
	location ^~ /sportarr/api/ {
	    auth_basic off;
	    $(nginx_error_quiet)
	    proxy_pass http://127.0.0.1:${port};
	    # the client's own address, never one it sent (the nested locations below inherit it)
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Real-IP \$remote_addr;${noauth}${access_log}

	    # its login page sends the password in the body, which fail2ban does not see (nginx_login_zone)
	    location ~* ^/sportarr/api/login {
	        $(nginx_login_limit login)
	        proxy_pass http://127.0.0.1:${port};
	    }

	    # Sportarr serves these without its API key (stream proxy, media server agents): the site password stays
	    location ~* ^/sportarr/api/(iptv/stream|v1/stream|metadata|images)/ {
	        # with its wrong passwords, for fail2ban
	        error_log /var/log/nginx/error.log;
	        auth_basic "What's the password?";
	        auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username);
	        proxy_pass http://127.0.0.1:${port};
	    }
	}
NGX

#!/bin/bash
# Requestrr behind nginx: on 127.0.0.1 only, under /requestrr/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

port=$(requestrr_port)
# a proxy_pass without a port would take the whole nginx down
if [[ -z $port ]]; then
    echo_error "Could not find the Requestrr port in ${requestrr_unit}, Requestrr nginx config not written"
    exit 1
fi

# installed before nginx: it listened on every address, at the root
if grep -q '^Environment=Kestrel__Endpoints__Http__Url=http://0\.0\.0\.0:' "$requestrr_unit"; then
    nginx_rewrite_stopped requestrr root "$requestrr_unit" "Could not move Requestrr to 127.0.0.1 under /requestrr" \
        sed -e 's|^Environment=Kestrel__Endpoints__Http__Url=http://0\.0\.0\.0:|Environment=Kestrel__Endpoints__Http__Url=http://127.0.0.1:|' \
        -e 's|^Environment=REQUESTRR_BASE_URL=.*|Environment=REQUESTRR_BASE_URL=/requestrr|'
fi

# no basic auth: Requestrr has its own login, its web UI sends its token in the same Authorization header
nginx_login_zone
nginx_app_conf /etc/nginx/apps/requestrr.conf "Requestrr" <<- NGX || exit 1
	location /requestrr/ {
	    proxy_pass http://127.0.0.1:${port};
	    proxy_http_version 1.1;
	    proxy_set_header Host \$host;
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    auth_basic off;

	    # its login, which nothing else slows down. It also takes it with a trailing slash
	    location ~* ^/requestrr/api/auth/login {
	        limit_req zone=swizzin_login burst=10 nodelay;
	        limit_req_status 429;
	        proxy_pass http://127.0.0.1:${port};
	    }
	}
NGX

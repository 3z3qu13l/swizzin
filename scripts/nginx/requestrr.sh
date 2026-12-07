#!/bin/bash
# Requestrr behind nginx: on 127.0.0.1 only, under /requestrr/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

port=$(requestrr_port)
# a proxy_pass without a port would take the whole nginx down
if [[ -z $port ]]; then
    echo_error "Could not find the Requestrr port in ${requestrr_unit}, Requestrr nginx config not written"
    exit 1
fi

# no basic auth: Requestrr has its own login, its web UI sends its token in the same Authorization header
cat > /etc/nginx/apps/requestrr.conf <<- NGX
	location /requestrr/ {
	    proxy_pass http://127.0.0.1:${port};
	    proxy_http_version 1.1;
	    proxy_set_header Host \$host;
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    auth_basic off;
	}
NGX

# installed before nginx: it listened on every address, at the root
if grep -q '^Environment=Kestrel__Endpoints__Http__Url=http://0\.0\.0\.0:' "$requestrr_unit"; then
    sed -i -e 's|^Environment=Kestrel__Endpoints__Http__Url=http://0\.0\.0\.0:|Environment=Kestrel__Endpoints__Http__Url=http://127.0.0.1:|' \
        -e 's|^Environment=REQUESTRR_BASE_URL=.*|Environment=REQUESTRR_BASE_URL=/requestrr|' "$requestrr_unit"
    systemctl daemon-reload
    systemctl try-restart requestrr
fi

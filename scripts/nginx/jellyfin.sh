#!/usr/bin/env bash
#
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
# as the folder's owner (jellyfin since the install chowns it): root would follow a link planted there
owner=$(stat -c %U /etc/jellyfin)
# nginx, on 127.0.0.1, is a known proxy: else Jellyfin ignores X-Forwarded-For and takes every client for a local one.
# Added to the admin's own proxies, if any
edit=(sed -z -e 's|<LocalNetworkAddresses />|<LocalNetworkAddresses>\n    <string>127.0.0.1</string>\n  </LocalNetworkAddresses>|g' -e 's#<BaseUrl />#<BaseUrl>/jellyfin</BaseUrl>#g'
    -e 's|<KnownProxies />|<KnownProxies>\n    <string>127.0.0.1</string>\n  </KnownProxies>|'
    -e '/<string>127\.0\.0\.1<\/string>\s*\(<string>[^<]*<\/string>\s*\)*<\/KnownProxies>/! s|<KnownProxies>|<KnownProxies>\n    <string>127.0.0.1</string>|')
if nginx_filter_changes "$owner" /etc/jellyfin/network.xml "${edit[@]}"; then
    active=$(systemctl is-active jellyfin)
    [[ $active == "active" ]] && systemctl -q stop jellyfin.service
    _rewrite_file "$owner" /etc/jellyfin/network.xml "${edit[@]}" || echo_warn "Could not set Jellyfin's address, base URL and known proxy (see $log)"
    if [[ $active == "active" ]]; then
        systemctl -q start jellyfin.service
    fi
fi
#
# Create our nginx application conf for jellyfin
cat > /etc/nginx/apps/jellyfin.conf <<- NGINXCONF
	location /jellyfin {
		proxy_pass https://127.0.0.1:8920;
		#
		proxy_pass_request_headers on;
		#
		proxy_set_header Host \$proxy_host;
		#
		proxy_http_version 1.1;
		#
		proxy_set_header X-Real-IP              \$remote_addr;
		proxy_set_header X-Forwarded-For        \$proxy_add_x_forwarded_for;
		proxy_set_header X-Forwarded-Proto      \$scheme;
		proxy_set_header X-Forwarded-Protocol   \$scheme;
		proxy_set_header X-Forwarded-Host       \$http_host;
		#
		proxy_set_header Upgrade                \$http_upgrade;
		proxy_set_header Connection             \$http_connection;
		#
		proxy_set_header X-Forwarded-Ssl        on;
		#
		proxy_redirect                          off;
		proxy_buffering                         off;
		auth_basic                              off;
	}
NGINXCONF

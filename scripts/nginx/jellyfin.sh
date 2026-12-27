#!/usr/bin/env bash
#
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/jellyfin
. /etc/swizzin/sources/functions/jellyfin
# as the folder's owner (jellyfin since the install chowns it): root would follow a link planted there
owner=$(stat -c %U /etc/jellyfin)
# nginx, on 127.0.0.1, is a known proxy: else Jellyfin ignores X-Forwarded-For and takes every client for a local one.
# Added to the admin's own proxies, if any
edit=(sed -z -e 's|<LocalNetworkAddresses />|<LocalNetworkAddresses>\n    <string>127.0.0.1</string>\n  </LocalNetworkAddresses>|g' -e 's#<BaseUrl />#<BaseUrl>/jellyfin</BaseUrl>#g'
    -e 's|<KnownProxies />|<KnownProxies>\n    <string>127.0.0.1</string>\n  </KnownProxies>|'
    -e '/<string>127\.0\.0\.1<\/string>\s*\(<string>[^<]*<\/string>\s*\)*<\/KnownProxies>/! s|<KnownProxies>|<KnownProxies>\n    <string>127.0.0.1</string>|')
port=$(_read_owned "$jellyfin_xml" | xml_value InternalHttpPort 2> /dev/null)
_valid_port "$port" || port=8096
# plain HTTP inside this server: a video is not encrypted twice. Jellyfin only sends plain HTTP to its HTTPS port when no
# proxy it knows says that the visitor came over HTTPS
upstream=http://127.0.0.1:${port}
nginx_rewrite_stopped jellyfin "$owner" "$jellyfin_xml" "Could not set Jellyfin's address, base URL and known proxy" "${edit[@]}" &&
    # a network.xml edited by hand may have no list to add it to: it would then send plain HTTP to its own HTTPS port
    _as_user "$owner" grep -qzP '<KnownProxies>(\s*<string>[^<]*</string>)*\s*<string>127\.0\.0\.1</string>' "$jellyfin_xml" ||
    upstream=https://127.0.0.1:8920
#
# Create our nginx application conf for jellyfin
nginx_login_zone
nginx_app_conf /etc/nginx/apps/jellyfin.conf "Jellyfin" <<- NGINXCONF || exit 1
	location /jellyfin {
		proxy_pass ${upstream};
		#
		proxy_pass_request_headers on;
		#
		proxy_set_header Host \$proxy_host;
		#
		proxy_http_version 1.1;
		#
		proxy_set_header X-Real-IP              \$remote_addr;
		proxy_set_header X-Forwarded-For        \$remote_addr;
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
		$(nginx_error_quiet)
		#
		# Jellyfin's own login, which locks no account by default, and password reset. It also takes them with a trailing
		# slash, and after /emby or /mediabrowser
		location ~* ^/jellyfin/(.*/)?users/(authenticatebyname|[^/]+/authenticate|forgotpassword) {
			$(nginx_login_limit login)
			proxy_pass ${upstream};
		}
	}
NGINXCONF

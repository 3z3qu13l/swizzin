#!/bin/bash
# navidrome nginx conf
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

user="$(_get_master_username)"
dir=$(navidrome_dir)
# the master's file: only a port number goes into nginx's config
if ! http_port=$(_user_conf_port "$user" "${dir}/navidrome.toml" Port); then
    echo_error "No valid Port in ${dir}/navidrome.toml: Navidrome's nginx config is not written"
    exit 1
fi

edit=(sed -e 's|^Address = .*|Address = "127.0.0.1"|' -e 's|^BaseUrl = .*|BaseUrl = "/navidrome"|')
# told that nginx is its proxy, it counts the wrong passwords of each visitor apart, not everyone's together. No header
# names who logged in: every local account could send it one. Never over the admin's own login by a proxy
_user_file_lacks "$user" -iE '^\s*\[?(ExtAuth|ReverseProxy)' "${dir}/navidrome.toml" &&
    edit+=(-e '1i ExtAuth.TrustedSources = "127.0.0.1/32"' -e '1i ExtAuth.UserHeader = ""')
# restarted only when one of them changes
nginx_rewrite_stopped navidrome "$user" "${dir}/navidrome.toml" "Could not set Navidrome's address, base URL and known proxy" "${edit[@]}"

nginx_login_zone
nginx_app_conf /etc/nginx/apps/navidrome.conf "Navidrome" <<- NGX || exit 1
	$(nginx_bare_redirect navidrome)

	location /navidrome/ {
	    proxy_pass http://127.0.0.1:${http_port};
	    include /etc/nginx/snippets/proxy-app.conf;
	    # a login by another proxy is the admin's to set up: never a name the visitor gives
	    proxy_set_header Remote-User "";
	    # its own login, the master's: its install fails when it cannot make the master its admin
	    auth_basic off;
	    # the apps of phones can send that password in the address (/rest/ping?u=&p=): kept out of nginx's logs, as
	    # Dispatcharr's
	    access_log off;
	    error_log /var/log/nginx/error.log crit;

	    # the login of its web page. Navidrome limits its apps', sent with each request
	    location /navidrome/auth/ {
	        $(nginx_login_limit login)
	        proxy_pass http://127.0.0.1:${http_port};
	    }
	}
NGX

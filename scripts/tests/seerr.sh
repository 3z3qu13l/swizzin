#!/usr/bin/env bash
# Seerr has its own nginx server block, not a /seerr location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

check_service "seerr" || BAD=true
echo_log_only "Checking that Seerr answers on its port"
curl -sSf "http://127.0.0.1:$(seerr_port)/api/v1/status" -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying http://127.0.0.1:$(seerr_port)/api/v1/status failed"
    BAD=true
}
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if seerr is reachable via nginx"
    # its setup page would make the first visitor the admin
    if ! seerr_setup_done && ! grep -q auth_basic_user_file "$seerr_nginx_conf"; then
        echo_warn "Seerr's setup is not done and nginx asks no password in front of it: run bash /etc/swizzin/scripts/nginx/seerr.sh, then systemctl reload nginx"
        BAD=true
    fi
    master=$(_get_master_username)
    password=$(_get_user_password "$master")
    password=${password//\\/\\\\}
    # the site password, asked until the setup is done, goes to curl on stdin, out of the process list
    curl -sSfk -K - "https://127.0.0.1:$(seerr_nginx_port)/api/v1/status" -o /dev/null >> "$log" 2>&1 <<< "user = \"${master}:${password//\"/\\\"}\"" || {
        echo_warn "Querying https://127.0.0.1:$(seerr_nginx_port)/api/v1/status failed"
        BAD=true
    }
fi

evaluate_bad "seerr"

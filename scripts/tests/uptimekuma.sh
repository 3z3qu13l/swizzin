#!/usr/bin/env bash
# Uptime Kuma has its own nginx server block, not a /uptimekuma location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

check_service "uptimekuma" || BAD=true
check_port_curl "$(uptimekuma_port)" || BAD=true
# its metrics open without a login once "Disable Auth" is ticked in its settings
check_login_asked "Uptime Kuma" "http://127.0.0.1:$(uptimekuma_port)/metrics" || BAD=true
# as its service runs it, for its Ping monitors
if ! systemd-run -q --wait --collect -p User="$(systemctl show -p User --value uptimekuma)" -p NoNewPrivileges=yes ping -c 1 -W 5 127.0.0.1 >> "$log" 2>&1; then
    echo_warn "Uptime Kuma cannot ping: its Ping monitors fail. Run: echo 'net.ipv4.ping_group_range = 0 2147483647' > ${uptimekuma_ping_conf}; sysctl -p ${uptimekuma_ping_conf}"
    BAD=true
fi
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if uptimekuma is reachable via nginx"
    curl -sSfk --connect-timeout 10 --max-time 30 "https://127.0.0.1:$(nginx_conf_port "$uptimekuma_nginx_conf")/" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1:$(nginx_conf_port "$uptimekuma_nginx_conf")/ failed"
        BAD=true
    }
fi

[[ ! -f /install/.nginx.lock ]] || check_login_limit -H $'Authorization:\tBasic eDp4' "Uptime Kuma" ":$(nginx_conf_port "$uptimekuma_nginx_conf")/metrics" || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
[[ ! -f /install/.nginx.lock ]] || check_local_guard "Uptime Kuma" "$(uptimekuma_port)" || BAD=true

evaluate_bad "uptimekuma"

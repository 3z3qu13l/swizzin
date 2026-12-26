#!/bin/bash

#shellcheck source=sources/functions/sabnzbd
. /etc/swizzin/sources/functions/sabnzbd

user=$(_get_master_username)
localversion=$(python3_venv_run sabnzbd python /opt/sabnzbd/SABnzbd.py --version 2>> "$log" | grep -m1 SABnzbd | cut -d- -f2)
latestversion=$(github_latest_or_exit SABnzbd sabnzbd/sabnzbd) || exit 1

# _sab_answers: waits up to 2 minutes for SABnzbd to answer where sabnzbd.ini has it listen ([misc] host, port,
# https)
function _sab_answers() {
    local host port https https_port scheme=http
    # shellcheck disable=SC2016 # the $ are awk's
    read -r host port https https_port < <(_as_user "$user" timeout 5 awk -F' *= *' '
        /^\[/ { s = $0; next }
        s == "[misc]" && $1 ~ /^(host|port|enable_https|https_port)$/ { gsub(/"/, "", $2); v[$1] = $2 }
        END { print (v["host"] == "" ? "-" : v["host"]), (v["port"] == "" ? "-" : v["port"]), v["enable_https"] + 0, (v["https_port"] == "" ? "-" : v["https_port"]) }' \
        "/home/${user}/.config/sabnzbd/sabnzbd.ini" 2>> "$log")
    _valid_port "$port" || port=8080
    # with no https_port of its own, HTTPS replaces HTTP on the port
    [[ $https == 1 && $https_port == - ]] && scheme=https
    wait_http --status '[1-4]??' "$(local_url "$scheme" "$host" "$port")" 120 -k
}

if dpkg --compare-versions "${localversion:-0.0}" lt "${latestversion}"; then
    # next to the current install, which release_swap replaces once the new one is complete
    sabnzbd_fetch "$latestversion" /opt/sabnzbd.new "$user"

    # sabnzbd.ini and its history database, which a new release may migrate
    python3_release_swap SABnzbd sabnzbd "$latestversion" "$localversion" _sab_answers "$user" \
        "/home/${user}/.config/sabnzbd" sabnzbd.ini admin/history1.db
    echo_success "SABnzbd upgraded to ${latestversion}"
else
    echo_info "Nothing to do! Current version (${localversion}) matches the remote version (${latestversion})"
    exit 0
fi

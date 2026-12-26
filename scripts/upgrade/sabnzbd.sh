#!/bin/bash

if [[ ! -f /install/.sabnzbd.lock ]]; then
    echo_error "SABnzbd not detected. Exiting!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
user=$(_get_master_username)
localversion=$(python3_venv_run sabnzbd python /opt/sabnzbd/SABnzbd.py --version 2>> "$log" | grep -m1 SABnzbd | cut -d- -f2)
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev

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
    echo_progress_start "Downloading latest source"
    # not a fixed name in /tmp, where any user could put their own archive first
    sab_dir=$(mktemp -d) || exit 1
    tmp_cleanup_add "$sab_dir"
    # stops before the current install is deleted
    wget -q --timeout=30 --tries=3 -O "$sab_dir/sabnzbd.tar.gz" "$latest" || {
        echo_error "Failed to download SABnzbd ${latestversion}"
        exit 1
    }
    # next to the current install, which release_swap replaces once the new one is complete
    new=/opt/sabnzbd.new
    rm -rf "$new"
    mkdir "$new" || exit 1
    if ! tar xzf "$sab_dir/sabnzbd.tar.gz" --strip-components=1 -C "$new" >> "$log" 2>&1; then
        echo_error "Failed to extract SABnzbd ${latestversion}, the current version stays"
        rm -rf "$new"
        exit 1
    fi
    chmod 755 "$new"
    chown -R "${user}:" "$new"
    echo_progress_done

    # sabnzbd.ini and its history database, which a new release may migrate
    python3_release_swap SABnzbd sabnzbd "$latestversion" "$localversion" _sab_answers "$user" \
        "/home/${user}/.config/sabnzbd" sabnzbd.ini admin/history1.db
    echo_success "SABnzbd upgraded to ${latestversion}"
else
    echo_info "Nothing to do! Current version (${localversion}) matches the remote version (${latestversion})"
    exit 0
fi

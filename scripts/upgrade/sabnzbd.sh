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
localversion=$(python3_venv_run sabnzbd python /opt/sabnzbd/SABnzbd.py --version | grep -m1 SABnzbd | cut -d- -f2)
latestversion=$(github_latest_version sabnzbd/sabnzbd) || {
    echo_error "Failed to query GitHub for latest sabnzbd version"
    exit 1
}
latest="https://github.com/sabnzbd/sabnzbd/archive/refs/tags/${latestversion}.tar.gz"

apt_install par2 p7zip-full python3-dev python3-setuptools python3-pip python3-venv libffi-dev libssl-dev libglib2.0-dev libdbus-1-dev

# _sab_answers: waits up to 2 minutes for SABnzbd to answer where sabnzbd.ini has it listen ([misc] host, port,
# https). When the new release does not and release_swap is to put the previous one back, first puts back the venv
# as it was before pip, so the previous release starts with its own
function _sab_answers() {
    local host port https https_port scheme=http
    read -r host port https https_port < <(_as_user "$user" timeout 5 awk -F' *= *' '
        /^\[/ { s = $0; next }
        s == "[misc]" && $1 ~ /^(host|port|enable_https|https_port)$/ { gsub(/"/, "", $2); v[$1] = $2 }
        END { print (v["host"] == "" ? "-" : v["host"]), (v["port"] == "" ? "-" : v["port"]), v["enable_https"] + 0, (v["https_port"] == "" ? "-" : v["https_port"]) }' \
        "/home/${user}/.config/sabnzbd/sabnzbd.ini" 2>> "$log")
    _valid_port "$port" || port=8080
    # with no https_port of its own, HTTPS replaces HTTP on the port
    [[ $https == 1 && $https_port == - ]] && scheme=https
    case $host in
        - | 0.0.0.0 | ::) host=127.0.0.1 ;;
        *:*) host="[${host}]" ;;
    esac
    [[ $host =~ ^[][0-9A-Za-z.:-]+$ ]] || host=127.0.0.1
    wait_http "${scheme}://${host}:${port}/" 120 -k && return 0
    [[ -n $venv_swap && -d /opt/sabnzbd.old && -n $had_ini ]] && _sab_venv_back
    return 1
}

# _sab_venv_back: puts the copy of the venv made before pip back in its place, by renames: a running SABnzbd is without
# a venv only between two of them. When that fails, the copy stays out of the exit cleanup, and its path is printed
function _sab_venv_back() {
    local i
    venv_swap=
    rm -rf "${venv}.failed"
    if mv "$venv" "${venv}.failed" && mv "$venv_bak" "$venv"; then
        rm -rf "${venv}.failed"
        return 0
    fi
    for i in "${!tmp_cleanup_paths[@]}"; do
        [[ ${tmp_cleanup_paths[i]} == "$venv_bak" ]] && unset 'tmp_cleanup_paths[i]'
    done
    echo_warn "Could not put back the venv of the previous SABnzbd: it is in ${venv_bak}. Run systemctl stop sabnzbd; rm -rf ${venv} ${venv}.failed; mv ${venv_bak} ${venv}; systemctl start sabnzbd"
    return 1
}

# _sab_exit: the EXIT trap once the venv may have changed. When the script stops (pip, or release_swap exiting) with
# the previous code in /opt/sabnzbd, puts back the venv that goes with it
function _sab_exit() {
    if [[ -n $venv_swap && $(stat -c %i /opt/sabnzbd 2> /dev/null) != "$new_ino" ]]; then
        _sab_venv_back
    fi
    tmp_exit
}

if dpkg --compare-versions ${localversion:-0.0} lt ${latestversion}; then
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
    chown -R ${user}: "$new"
    echo_progress_done

    echo_progress_start "Checking pip requirements"
    venv=/opt/.venv/sabnzbd
    venv_bak=/opt/.venv/sabnzbd.bak
    rm -rf "$venv_bak"
    tmp_cleanup_add "$venv_bak"
    if ! cp -a "$venv" "$venv_bak"; then
        rm -rf "$new"
        echo_error "Could not copy the SABnzbd venv before upgrading it, the current version stays"
        exit 1
    fi
    new_ino=$(stat -c %i "$new")
    venv_swap=1
    trap _sab_exit EXIT
    if ! python3_venv_run sabnzbd pip install -r "$new/requirements.txt" >> "$log" 2>&1; then
        rm -rf "$new"
        echo_error "SABnzbd's python dependencies failed to install, the current version stays (see $log)"
        exit 1
    fi
    echo_progress_done
    # release_swap backs up the data, and can roll back, only with a sabnzbd.ini
    had_ini=
    [[ -f /home/${user}/.config/sabnzbd/sabnzbd.ini ]] && had_ini=1
    # sabnzbd.ini and its history database, which a new release may migrate
    release_swap SABnzbd sabnzbd /opt/sabnzbd "$latestversion" "$localversion" _sab_answers "$user" \
        "/home/${user}/.config/sabnzbd" sabnzbd.ini admin/history1.db
    venv_swap=
    echo_success "SABnzbd upgraded to ${latestversion}"
else
    echo_info "Nothing to do! Current version (${localversion}) matches the remote version (${latestversion})"
    exit 0
fi

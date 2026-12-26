#!/bin/bash
# Mylar upgrader for Swizzin: the new release stays only once it answers, otherwise the old code, venv, config.ini
# and mylar.db come back
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

if [[ ! -f /install/.mylar.lock ]]; then
    echo_error "Mylar doesn't appear to be installed!"
    exit 1
fi

# Puts the venv copied before pip back in its place. When that fails, the copy stays out of the exit cleanup, and its
# path is printed
function _mylar_venv_back() {
    if mv /opt/.venv/mylar "$mylar_tmp/failed-venv" && mv "$venv_bak" /opt/.venv/mylar; then
        return 0
    fi
    tmp_cleanup_keep "$venv_bak"
    echo_error "Could not put back the venv of the old Mylar: it is in ${venv_bak}. Run systemctl stop mylar; rm -rf /opt/.venv/mylar; mv ${venv_bak} /opt/.venv/mylar; systemctl start mylar"
    return 1
}

# Puts the old code and venv back, then config.ini and mylar.db as they were before the upgrade, and exits
function _mylar_rollback() {
    systemctl -q stop mylar
    if { [[ -e /opt/mylar ]] && ! mv /opt/mylar "$mylar_tmp/failed"; } || ! mv "$mylar_tmp/old" /opt/mylar; then
        echo_error "Could not upgrade Mylar, nor put the old one back: it is in $mylar_tmp/old, its config.ini and mylar.db in $backup"
        exit 1
    fi
    _mylar_venv_back || exit 1
    _as_user "$master" cp -p "${backed_up[@]/#/$backup/}" "$conf_dir/" 2>> "$log" ||
        echo_warn "Could not put back Mylar's config.ini and mylar.db: copy them from $backup to $conf_dir"
    rm -rf "$mylar_tmp"
    # a crash loop hit the start limit, which refuses any start until reset
    systemctl -q reset-failed mylar
    [[ $was_active == active ]] && systemctl -q start mylar
    echo_error "Mylar ${mylar_latest} did not answer (see $log): the old one is back, with its config.ini and mylar.db"
    exit 1
}

master=$(_get_master_username)
_mylar_latest
# the master's file: read as them, and only a version number goes into the backup's name
current=$(_as_user "$master" head -c 32 /opt/mylar/.swizzin-version 2> /dev/null)
[[ $current =~ ^[0-9]+(\.[0-9]+)*$ ]] || current=
# a distribution upgrade changed the Python version, and box update could not repair the installed release
rebuild=
python3_venv_ok mylar || rebuild=1
if [[ -z $rebuild && $current == "${mylar_latest#v}" ]]; then
    echo_info "Mylar is already at ${current}"
    exit 0
fi
conf_dir=/home/${master}/.config/mylar
# one per old version, so the copy made before an upgrade survives a rerun
backup=$conf_dir/swizzin-backup-${current:-unknown}
port=$(mylar_port "$master") || {
    echo_error "Mylar's http_port in ${conf_dir}/config.ini is not a number, not upgrading"
    exit 1
}
# _download_latest installs the new release's requirements into the venv
venv_bak=/opt/.venv/mylar.bak
rm -rf "$venv_bak"
tmp_cleanup_add "$venv_bak"
cp -a /opt/.venv/mylar "$venv_bak" || {
    echo_error "Could not copy Mylar's venv before upgrading it, not upgrading"
    exit 1
}
[[ -z $rebuild ]] || python3_venv "$master" mylar
_download_latest

was_active=$(systemctl is-active mylar)
# the broken venv had left it stopped
[[ -n $rebuild ]] && systemctl -q is-enabled mylar && was_active=active
# a lost SSH session or a Ctrl-C would leave it stopped, between two versions
trap '' INT HUP TERM
# stopped only now, so a failed download leaves it running; it writes config.ini when it stops
systemctl -q stop mylar
echo_progress_start "Backing up config.ini and mylar.db to $backup"
backed_up=()
for f in config.ini mylar.db; do
    _as_user "$master" test -f "$conf_dir/$f" && backed_up+=("$f")
done
# as the master: their folder
if ! _as_user "$master" mkdir -p "$backup" 2>> "$log" ||
    ! _as_user "$master" cp -p "${backed_up[@]/#/$conf_dir/}" "$backup/" 2>> "$log"; then
    _mylar_venv_back
    rm -rf "$mylar_tmp"
    [[ $was_active == active ]] && systemctl -q start mylar
    echo_error "Could not back up Mylar's config.ini and mylar.db, not upgrading (see $log)"
    exit 1
fi
echo_progress_done

echo_progress_start "Installing Mylar ${mylar_latest}"
if ! mv /opt/mylar "$mylar_tmp/old"; then
    _mylar_venv_back
    rm -rf "$mylar_tmp"
    [[ $was_active == active ]] && systemctl -q start mylar
    echo_error "Could not move the old Mylar aside, not upgrading"
    exit 1
fi
mv "$mylar_tmp/new" /opt/mylar || _mylar_rollback
echo_progress_done
# started even when it was stopped, to check the new release; its first start migrates the database
systemctl -q start mylar
echo_info "Waiting up to 5 minutes for Mylar ${mylar_latest} to answer"
answered=
deadline=$((SECONDS + 300))
while ((SECONDS < deadline)); do
    if [[ $(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "http://127.0.0.1:${port}/") != 000 ]]; then
        answered=1
        break
    fi
    # a crash loop ends in the failed state
    systemctl -q is-failed mylar && break
    sleep 2
done
[[ -n $answered ]] || _mylar_rollback
python3_venv_drop_old mylar
rm -rf "$mylar_tmp"
[[ $was_active == active ]] || systemctl -q stop mylar
echo_info "config.ini and mylar.db from before the upgrade are in $backup"
echo_success "Mylar upgraded"

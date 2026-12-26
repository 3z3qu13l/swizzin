#!/bin/bash
#
# Tautulli installer
#
# Author             :   QuickBox.IO | liara
# Ported to swizzin by liara
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)

# Tautulli ships its libraries in its repo: the venv only needs the system Python (3.11 or newer)
apt_install python3-venv

# before the venv, which belongs to it. Its own group, not nogroup, which other services share: an older account with
# nogroup gets it as its primary group
if ! { id -u tautulli > /dev/null 2>&1 || adduser --system --group --no-create-home tautulli >> "${log}" 2>&1; } ||
    ! { getent group tautulli > /dev/null || addgroup --system --quiet tautulli >> "${log}" 2>&1; } ||
    ! { [[ $(id -gn tautulli) == tautulli ]] || usermod -g tautulli tautulli >> "${log}" 2>&1; }; then
    echo_error "Could not set up the tautulli account or its group, see ${log}"
    exit 1
fi

python3_venv tautulli tautulli

cd /opt || exit 1
echo_progress_start "Cloning Tautulli at its latest release"
# a checkout box remove kept, with the settings and database in it, is used again
if [[ -d /opt/tautulli/.git ]]; then
    git_update_kept /opt/tautulli
    # the folder only: the account wrote what is in it, and root never walks a tree it can change
    chown tautulli:tautulli /opt/tautulli
elif git clone -b master https://github.com/Tautulli/Tautulli.git tautulli >> "${log}" 2>&1; then
    # a clone left at the branch's head would be used again as a kept checkout by the next try
    if ! git_reset_to_release /opt/tautulli Tautulli/Tautulli; then
        rm -rf /opt/tautulli
        exit 1
    fi
    # only root wrote the clone
    chown -R tautulli:tautulli /opt/tautulli
else
    # a folder left by an earlier install that failed later makes git clone refuse
    echo_error "Could not clone Tautulli into /opt/tautulli, see ${log}. If /opt/tautulli is left from an earlier attempt, delete it, then run box install tautulli again"
    exit 1
fi
echo_progress_done

echo_progress_start "Setting up Tautulli"
# its config holds the Plex token and API key, its database the watch history
chmod 700 /opt/tautulli
# behind nginx from its first start: nginx/tautulli.sh only moves a Tautulli installed before nginx
host=0.0.0.0 proxy=0
[[ -f /install/.nginx.lock ]] && host=127.0.0.1 proxy=1
# the master's login from the first start: Tautulli has none, or a random one it only writes in its log
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli
if [[ ! -f $tautulli_config ]]; then
    printf '[General]\nhttp_host = %s\nhttp_port = 8181\nhttp_root = ""\nhttp_proxy = %s\n' "$host" "$proxy" | runuser -u tautulli -- tee "$tautulli_config" > /dev/null
elif [[ $proxy == 0 ]]; then
    # settings kept from when nginx was there
    _rewrite_file tautulli "$tautulli_config" "${tautulli_open[@]}" || echo_warn "Could not write $tautulli_config: Tautulli may only answer on 127.0.0.1"
fi
if ! tautulli_set_password "$user" "$(_get_user_password "$user")"; then
    echo_error "Could not set Tautulli's login (see $log)"
    exit 1
fi
echo_progress_done

echo_progress_start "Enabling Tautulli Systemd configuration"
cat > /etc/systemd/system/tautulli.service << PPY
[Unit]
Description=Tautulli - Stats for Plex Media Server usage
Wants=network-online.target
After=network-online.target

[Service]
# keys-visible: its own account, no user's keys are open to it
ExecStart=/opt/.venv/tautulli/bin/python3 /opt/tautulli/Tautulli.py --quiet --daemon --nolaunch --config /opt/tautulli/config.ini --datadir /opt/tautulli
GuessMainPID=no
Type=forking
User=tautulli
Group=tautulli
$(unit_sandbox /opt/tautulli)
# no Google Analytics event at each start: it sends the Plex server's ID and the country of the server's address. Beats
# config.ini and the first-run wizard's box
Environment=TAUTULLI_SYSTEM_ANALYTICS=0
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
PPY

systemctl enable -q --now tautulli 2>&1 | tee -a "$log"
app_must_start Tautulli tautulli wait_http http://127.0.0.1:8181/ 300

echo_progress_done "Tautulli started"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/tautulli.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_warn_open Tautulli "http://<your server>:8181"
fi
touch /install/.tautulli.lock

echo_success "Tautulli installed"

#!/bin/bash
# rTorrent installer
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

function _rconf() {
    local piece_mem
    # low_diskspace closes the downloading torrents when less than 5 GB is free: a full disk makes writes to rTorrent's
    # memory-mapped files fail (SIGBUS), and the other apps on the disk fail too. Seeding torrents write nothing and keep
    # running; a closed torrent is started again by hand
    # rTorrent's default ignores the RAM (32 GB on 0.16): a quarter of it per user, from 256 MB to 4 GB
    piece_mem=$(awk '/^MemTotal:/ {m = int($2 / 4096); print (m < 256 ? 256 : m > 4096 ? 4096 : m)}' /proc/meminfo)
    # a config the user wrote, for an rTorrent of their own, is kept aside
    # (never over an earlier copy: a second run would save swizzin's own config over the user's)
    if [[ -e /home/${user}/.rtorrent.rc && ! -e /home/${user}/.rtorrent.rc.bak ]]; then
        if ! _as_user "${user}" cp -p "/home/${user}/.rtorrent.rc" "/home/${user}/.rtorrent.rc.bak"; then
            echo_warn "Could not save ${user}'s .rtorrent.rc, it is left as it is"
            return 1
        fi
        echo_info "${user}'s .rtorrent.rc is saved as .rtorrent.rc.bak"
    fi
    _as_user "${user}" tee "/home/${user}/.rtorrent.rc" > /dev/null << EOF || {
# -- START HERE --
directory.default.set = /home/${user}/torrents/rtorrent
encoding.add = UTF-8
encryption = allow_incoming,try_outgoing,enable_retry
network.port_random.set = yes
network.port_range.set = $port-$portend
network.scgi.open_local = /var/run/${user}/.rtorrent.sock
schedule2 = chmod_scgi_socket, 0, 0, "execute2=chmod,\"g+w,o=\",/var/run/${user}/.rtorrent.sock"
network.tos.set = throughput
pieces.hash.on_completion.set = no
pieces.preload.type.set = 1
pieces.preload.min_rate.set = 50000
schedule = low_diskspace,5,60,((close_low_diskspace,5120M))
pieces.memory.max.set = ${piece_mem}M
protocol.pex.set = no
schedule = watch_directory,5,5,load.start=/home/${user}/rwatch/*.torrent
session.path.set = /home/${user}/.sessions/
throttle.global_down.max_rate.set = 0
throttle.global_up.max_rate.set = 0
throttle.max_peers.normal.set = 100
throttle.max_peers.seed.set = -1
throttle.max_uploads.global.set = 100
throttle.min_peers.normal.set = 1
throttle.min_peers.seed.set = -1
trackers.use_udp.set = yes
schedule2 = session_save, 1200, 3600, ((session.save))
method.set_key = event.download.inserted, 2_save_session, ((d.save_full_session))

execute = {sh,-c,/usr/bin/php /srv/rutorrent/php/initplugins.php ${user} &}

# -- END HERE --
EOF
        echo_warn "Could not write .rtorrent.rc for ${user}"
        return 1
    }
    rtorrent_rc_convert "${user}"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    _home_private "${user}" >> "$log" 2>&1
}

function _makedirs() {
    _as_user "${user}" mkdir -p "/home/${user}/torrents/rtorrent" "/home/${user}/.sessions" "/home/${user}/rwatch" 2>> "$log" || {
        echo_warn "Could not create the rTorrent folders of ${user}"
        return 1
    }
    _www_acl_served "${user}" torrents/rtorrent >> "$log" 2>&1 || echo_warn "Could not let nginx read /home/${user}/torrents/rtorrent"
    rtorrent_socket_acl "${user}"
}

# ExecStop: SIGINT is rTorrent's clean shutdown on every version (stopped announces, session saved), then it waits for it to
# exit before systemd sends SIGTERM to what is left of the unit. Not screen quit: it hangs up rTorrent and returns at once.
# Matched on its user (one rTorrent each) and command line: libtorrent renames the process (rtorrent-main), and MainPID is
# unknown when the unit started next to a left-over rTorrent.
# Restart: screen exits 0 when rTorrent dies, so systemd sees a clean stop and on-failure never fires: always, with a start
# limit for a crash loop. systemctl stop never triggers it; quitting rTorrent from its screen does
_systemd() {
    cat > /etc/systemd/system/rtorrent@.service << EOF
[Unit]
Description=rTorrent
After=network.target
StartLimitIntervalSec=300
StartLimitBurst=5

[Service]
Type=forking
User=%i
# no-sandbox: ruTorrent reads in /tmp what the commands it runs through rTorrent leave there
NoNewPrivileges=yes
$(unit_hide_keys %i)
ExecStartPre=-/bin/rm -f /home/%i/.sessions/rtorrent.lock
ExecStart=/usr/bin/screen -d -m -fa -S rtorrent /usr/bin/rtorrent
ExecStop=/bin/sh -c 'pkill -INT -u %i -f ^/usr/bin/rtorrent; while pgrep -u %i -f ^/usr/bin/rtorrent > /dev/null; do sleep 1; done'
Restart=always
RestartSec=10
WorkingDirectory=/home/%i/

[Install]
WantedBy=multi-user.target
EOF
}

export DEBIAN_FRONTEND=noninteractive

#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
if [[ -n $1 ]]; then
    user=$1
    rtorrent_port_range || exit 1
    _makedirs || exit 1
    _rconf || exit 1
    exit 0
fi

whiptail_rtorrent

tmp_exec
depends_rtorrent
if [[ ! $rtorrentver == repo ]]; then
    build_rtorrent
    install_rtorrent
else
    echo_info "Installing rtorrent with apt-get"
    apt_install rtorrent
fi
_systemd
# every swizzin user gets an instance, as box adduser gives one to a user added later; each its own port range
started=()
for user in $(_get_user_list); do
    echo_progress_start "Setting up rTorrent for ${user}"
    if rtorrent_port_range && _makedirs && _rconf; then
        systemctl enable -q --now "rtorrent@${user}" 2>> "$log"
        started+=("$user")
        echo_progress_done "rTorrent set up for ${user}"
    else
        echo_warn "rTorrent is not set up for ${user} and is not started"
    fi
done
mapfile -t down < <(units_stay_up "${started[@]/#/rtorrent@}")
peruser_down rtorrent "${started[*]}" "${down[@]#*@}" || exit 1

echo_success "rTorrent installed"
touch /install/.rtorrent.lock

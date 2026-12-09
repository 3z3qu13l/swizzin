#!/bin/bash
# shellcheck disable=SC2154 # log is exported by globals.sh
[[ -f /install/.rtorrent.lock ]] || exit 0
users=($(cut -d: -f1 < /etc/htpasswd))

#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent

# KillMode=none is deprecated, and a restart started the new rTorrent while the old one was still saving its session.
# Edited in place to keep any line added by hand; rTorrent running now stops with the new ExecStop, no restart needed
unit=/etc/systemd/system/rtorrent@.service
if [[ -f $unit ]] && grep -q '^KillMode=none$' "$unit"; then
    if grep -q '^ExecStop=/usr/bin/screen -X -S rtorrent quit$' "$unit"; then
        echo_progress_start "Letting systemd wait for rTorrent to save its session on stop"
        sed -i -e '/^KillMode=none$/d' -e "s|^ExecStop=/usr/bin/screen -X -S rtorrent quit\$|ExecStop=$(rtorrent_execstop)|" "$unit"
        systemctl daemon-reload
        echo_progress_done
    else
        echo_warn "${unit} has an ExecStop edited by hand and the deprecated KillMode=none: replace both with ExecStop=$(rtorrent_execstop), then systemctl daemon-reload"
    fi
fi

# screen exits 0 when rTorrent crashes, and the unit had no Restart=: it stayed down.
# Read by systemd at the daemon-reload, running rTorrent keeps running
if [[ -f $unit ]] && ! grep -qE '^(Restart|StartLimitIntervalSec|StartLimitBurst)=' "$unit"; then
    echo_progress_start "Letting systemd restart rTorrent after a crash"
    sed -i -e "/^\[Unit\]$/r /dev/stdin" "$unit" <<< "$(rtorrent_unit_startlimit)"
    sed -i -e "/^ExecStop=/r /dev/stdin" "$unit" <<< "$(rtorrent_unit_restart)"
    systemctl daemon-reload
    echo_progress_done
fi

for u in "${users[@]}"; do
    restart=0
    if [[ -f /home/${u}/.rtorrent.rc ]]; then
        # rTorrent opened its session folder to everyone at each start, and chmodded an rpc.socket nothing uses.
        # Run as the user: a link they put there is never followed as root
        if runuser -u "${u}" -- grep -qE "^execute.nothrow = chmod,777,/home/${u}/(\.config/rpc\.socket|\.sessions)$" /home/${u}/.rtorrent.rc; then
            runuser -u "${u}" -- sed -i -E "/^execute.nothrow = chmod,777,\/home\/${u}\/(\.config\/rpc\.socket|\.sessions)$/d" /home/${u}/.rtorrent.rc 2>> "$log"
            runuser -u "${u}" -- chmod 755 /home/${u}/.sessions 2>> "$log"
        fi
        # ruTorrent's Get .torrent reads the session folder, which rTorrent 0.16.25+ wrote 0600
        if rtorrent_installed_atleast 0.16.26 && ! _as_user "${u}" grep -qE '^\s*session\.umask\.set\b' "/home/${u}/.rtorrent.rc"; then
            rtorrent_rc_convert "${u}"
            _as_user "${u}" grep -qE '^\s*session\.umask\.set\b' "/home/${u}/.rtorrent.rc" && restart=1
        fi
        # min_rate did nothing while preload stayed off (type 0): madvise reads ahead what peers are about to get.
        # Read at rTorrent's next start, no restart for it
        if ! runuser -u "${u}" -- grep -qE '^\s*pieces\.preload\.type(\.set)?\b' /home/${u}/.rtorrent.rc &&
            runuser -u "${u}" -- grep -qE '^\s*pieces\.preload\.min_rate\.set\b' /home/${u}/.rtorrent.rc; then
            runuser -u "${u}" -- sed -i -E '0,/^\s*pieces\.preload\.min_rate\.set\b/s//pieces.preload.type.set = 1\n&/' /home/${u}/.rtorrent.rc 2>> "$log"
        fi
        # Read at rTorrent's next start, no restart for it
        if ! runuser -u "${u}" -- grep -q 'close_low_diskspace' /home/${u}/.rtorrent.rc &&
            runuser -u "${u}" -- grep -qE '^\s*pieces\.preload\.min_rate\.set\b' /home/${u}/.rtorrent.rc; then
            runuser -u "${u}" -- sed -i -E "0,/^\s*pieces\.preload\.min_rate\.set\b.*/s//&\n$(rtorrent_low_diskspace)/" /home/${u}/.rtorrent.rc 2>> "$log"
        fi
        if id -u "$u" > /dev/null 2>&1 && [[ -d /home/${u}/.sessions ]] &&
            ! getfacl -cp "/home/${u}/.sessions" 2> /dev/null | grep -q "^default:user:$(rutorrent_web_account):r"; then
            rtorrent_session_acl "$u" >> "$log" 2>&1 || echo_warn "Could not let ruTorrent read /home/${u}/.sessions, Get .torrent will fail"
        fi
    fi
    if rtorrent_socket_acl_needed "$u"; then rtorrent_socket_acl "$u"; fi
    if [[ $restart = 1 ]]; then
        echo_progress_start "Restarting rtorrent for ${u} after config update"
        systemctl try-restart rtorrent@${u}
        echo_progress_done
    fi
done

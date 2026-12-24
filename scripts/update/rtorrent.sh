#!/bin/bash
# shellcheck disable=SC2154 # log is exported by globals.sh
[[ -f /install/.rtorrent.lock ]] || exit 0
readarray -t users < <(_get_user_list)

#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent

# a unit written before unit_hide_keys: a drop-in adds it, applied at rTorrent's next start (no restart for it, it
# would stop the downloads). ruTorrent's file manager runs its commands through rTorrent: this closes the folders to it too. Skipped
# when the unit or a drop-in names them. 10-: read before the override.conf of systemctl edit
unit=/etc/systemd/system/rtorrent@.service
if [[ -f $unit ]] && ! grep -qs '^\s*InaccessiblePaths\s*=.*/\.ssh' "$unit" "${unit}.d"/*.conf; then
    if mkdir -p "${unit}.d" && { echo '[Service]' && unit_hide_keys %i; } > "${unit}.d/10-swizzin-keys.conf"; then
        systemctl daemon-reload
        echo_info "From its next start, rTorrent and the scripts it runs can no longer use the user's SSH and GPG keys. To allow a script that needs them (rsync, scp): systemctl edit rtorrent@, add [Service] and an empty InaccessiblePaths= line"
    else
        rm -f "${unit}.d/10-swizzin-keys.conf"
        echo_warn "Could not write ${unit}.d/10-swizzin-keys.conf: rTorrent can still open ~/.ssh and ~/.gnupg"
    fi
fi

for u in "${users[@]}"; do
    restart=0
    if [[ -f /home/${u}/.rtorrent.rc ]]; then
        # ruTorrent's Get .torrent reads the session folder, which rTorrent 0.16.25+ writes 0600: also after an OS
        # upgrade that brings a newer distribution rTorrent (repo), which no box upgrade rtorrent converts
        if rtorrent_installed_atleast 0.16.26 && ! _as_user "${u}" grep -qE '^\s*session\.umask\.set\b' "/home/${u}/.rtorrent.rc"; then
            rtorrent_rc_convert "${u}"
            _as_user "${u}" grep -qE '^\s*session\.umask\.set\b' "/home/${u}/.rtorrent.rc" && restart=1
        fi
        if id -u "$u" > /dev/null 2>&1 && [[ -d /home/${u}/.sessions ]] &&
            ! getfacl -cp "/home/${u}/.sessions" 2> /dev/null | grep -q "^default:user:$(rutorrent_web_account):r"; then
            rtorrent_session_acl "$u" >> "$log" 2>&1 || echo_warn "Could not let ruTorrent read /home/${u}/.sessions, Get .torrent will fail"
        fi
    fi
    if rtorrent_socket_acl_needed "$u"; then rtorrent_socket_acl "$u"; fi
    if [[ $restart = 1 ]]; then
        echo_progress_start "Restarting rtorrent for ${u} after config update"
        systemctl try-restart "rtorrent@${u}"
        echo_progress_done
    fi
done

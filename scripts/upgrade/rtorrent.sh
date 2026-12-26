#!/bin/bash
# rtorrent upgrade/downgrade/reinstall script
# shellcheck disable=SC2154 # log is exported by globals.sh
# Author: liara
# no-rollback: restore_old_rtorrent reinstalls the former packages when the new ones cannot be installed. Once
# they are, they stay: a line of one user's .rtorrent.rc can keep their rTorrent from starting, and must not take the others back

export DEBIAN_FRONTEND=noninteractive

#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
whiptail_rtorrent

# ruTorrent first: one too old for rTorrent 0.16 would run against it, with settings and plugins failing
target=$rtorrentver
[[ $target == repo ]] && target=$(get_candidate_version rtorrent)
if [[ -n $target ]] && dpkg --compare-versions "$target" ge 0.16 && rutorrent_too_old_for_016; then
    echo_info "Upgrading ruTorrent first: rTorrent ${target} needs ruTorrent ${rutorrent_rtorrent016_min} or newer"
    # its version decides: that script also fails when a user's rTorrent, which this upgrade may repair, does not answer
    bash /etc/swizzin/scripts/upgrade/rutorrent.sh
    if rutorrent_too_old_for_016; then
        echo_error "ruTorrent could not be upgraded to ${rutorrent_rtorrent016_min} or newer, so rTorrent stays as it is: fix that (box upgrade rutorrent), then run box upgrade rtorrent again"
        exit 1
    fi
fi

readarray -t users < <(_get_user_list)
mapfile -t running < <(units_running "${users[@]/#/rtorrent@}")

# its EXIT trap is replaced by restore_old_rtorrent, which calls tmp_exit, while the packages are replaced
tmp_exec

echo_progress_start "Checking rTorrent Dependencies ... "
depends_rtorrent
echo_progress_done
# the installed packages are copied aside: a build of the same version overwrites them in /root/dist
old_debs=()
rollback=$(mktemp -d)
tmp_cleanup_add "$rollback"
for p in libtorrent-rakshasa rtorrent; do
    v=$(dpkg-query -W -f='${Version}' "$p" 2> /dev/null)
    [[ -f /root/dist/${p}_${v}.deb ]] && cp "/root/dist/${p}_${v}.deb" "$rollback/" && old_debs+=("$rollback/${p}_${v}.deb")
done
old_repo=$(dpkg -l | grep -P 'libtorrent\d+')
# the build leaves the installed rTorrent alone: one that restarts meanwhile, or after a failed build, still finds it
[[ $rtorrentver == repo ]] || build_rtorrent

# from here until the new rTorrent is installed, put the previous one back if the upgrade stops
restore_old_rtorrent() {
    if [[ ${#old_debs[@]} -gt 0 ]]; then
        echo_warn "rTorrent upgrade failed, reinstalling the previous version"
        dpkg -i "${old_debs[@]}" >> "$log" 2>&1 && apt-mark hold rtorrent >> "$log" 2>&1
    elif [[ -n $old_repo ]]; then
        echo_warn "rTorrent upgrade failed, reinstalling rtorrent with apt"
        # in a subshell: an apt failure exits, and tmp_exit must still run
        (
            if check_installed libtorrent-rakshasa; then apt_remove libtorrent-rakshasa; fi
            apt_install rtorrent
        )
    else
        echo_error "rTorrent upgrade failed and no previous package was found to reinstall: run box upgrade rtorrent again"
    fi
    tmp_exit
}
trap restore_old_rtorrent EXIT

if [[ ! $rtorrentver == repo ]]; then
    install_rtorrent
else
    echo_progress_start "Removing old rTorrent binaries and libraries ... "
    remove_rtorrent
    echo_progress_done
    echo_progress_start "Installing rtorrent with apt-get ... "
    rtorrent_apt
    echo_progress_done
fi
# last check before the rollback is dropped: the version asked for is the one installed
installed=$(dpkg-query -W -f='${db:Status-Status} ${Version}' rtorrent 2> /dev/null)
if [[ $installed != "installed "* ]] || [[ $rtorrentver != repo && $installed != "installed $rtorrentver" ]]; then
    echo_error "The new rTorrent was not installed, check $log"
    exit 1
fi
trap tmp_exit EXIT
tmp_exec_restore
# the distribution's library, of the same version as the build's, would be loaded before it. In a subshell: apt can exit
if [[ $rtorrentver != repo ]]; then
    (remove_rtorrent 'libtorrent[0-9]*') || echo_warn "Could not remove the distribution's libtorrent (see $log), which rTorrent no longer uses: apt remove it"
fi

for u in "${users[@]}"; do
    rtorrent_rc_convert "$u"
    rtorrent_session_acl "$u" >> "$log" 2>&1
done

if rtorrent_installed_atleast 0.16; then
    echo_warn "rTorrent 0.16 renamed some commands. swizzin converted its own settings in each .rtorrent.rc, check any line you added yourself if rTorrent does not start."
    # a repo rTorrent that turned out 0.16 after all: ruTorrent was checked against the candidate version
    if rutorrent_too_old_for_016; then
        echo_warn "ruTorrent is older than ${rutorrent_rtorrent016_min}, which rTorrent 0.16 needs (settings and some plugins will fail). Run box upgrade rutorrent to get the latest version."
    fi
fi

restart_checked rTorrent "${running[@]}" || exit 1
echo_success "rTorrent upgraded"

#!/bin/bash
#
# [Quick Box :: Install rclone]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   DedSec | d2dyno
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# fuse3, not fuse: on Debian 12 and Ubuntu 24.04 fuse is FUSE 2, whose install removes fuse3 and what needs it (sshfs)
apt_install fuse3

# user_allow_other is system wide: any user could then mount a FUSE filesystem readable by nginx (www-data)
# and use its fake links to get files www-data can read served to them.
# rclone reads every RCLONE_* variable as one of its own flags, and "yes" is no boolean to it: every rclone command
# run with it exported fails
answer=$RCLONE_ALLOW_OTHER
unset RCLONE_ALLOW_OTHER
case $answer in
    yes | no) ;;
    "")
        if whiptail --title "rclone: let other services read the mount" --defaultno --yesno "Do you want services such as Plex, Emby or Jellyfin to read the rclone mount (~/cloud)?\n\nWARNING: this sets user_allow_other in /etc/fuse.conf, which lets ANY user on this server mount a FUSE filesystem that other accounts can read. A user can use it to make the web server hand them files they should not see (other users' served folders, /etc/htpasswd).\n\nAnswer Yes only if every user of this server is trusted." 17 78; then
            answer=yes
        fi
        ;;
    *) echo_warn "RCLONE_ALLOW_OTHER must be yes or no; \"$answer\" is read as no" ;;
esac

echo_progress_start "Downloading and installing rclone"
case "$(_os_arch)" in
    amd64 | arm64) ;;
    *)
        echo_error "$(_os_arch) is not supported by rclone"
        exit 1
        ;;
esac
if ! version=$(github_latest_version rclone/rclone); then
    echo_error "Could not find rclone's latest release on GitHub"
    exit 1
fi
rclone_tmp=$(mktemp -d) || exit 1
tmp_cleanup_add "$rclone_tmp"
asset="rclone-${version}-linux-$(_os_arch)"
url="https://github.com/rclone/rclone/releases/download/${version}/${asset}.zip"
# the release archive checked against its published SHA256SUMS, where rclone.org/install.sh ran unchecked as root
if ! curl -fsSL --connect-timeout 10 --speed-limit 1024 --speed-time 60 "$url" -o "$rclone_tmp/rclone.zip" >> "$log" 2>&1 ||
    ! release_sum_ok "$rclone_tmp/rclone.zip" "$url" SHA256SUMS ||
    ! unzip -q "$rclone_tmp/rclone.zip" -d "$rclone_tmp" >> "$log" 2>&1; then
    echo_error "Could not download a verified rclone ${version}, see $log"
    exit 1
fi
if ! install -m 755 "$rclone_tmp/$asset/rclone" /usr/bin/rclone ||
    ! install -D -m 644 "$rclone_tmp/$asset/rclone.1" /usr/local/share/man/man1/rclone.1; then
    echo_error "Could not install rclone ${version}"
    exit 1
fi
# man -k finds the page only once man-db's index lists it; not every server has man-db
if command -v mandb > /dev/null; then
    mandb -q >> "$log" 2>&1
fi
echo_progress_done

allow_other=""
if [[ $answer == yes ]]; then
    allow_other=" --allow-other"
    if ! grep -qx 'user_allow_other' /etc/fuse.conf 2> /dev/null; then
        if grep -qx '#user_allow_other' /etc/fuse.conf 2> /dev/null; then
            sed -i 's/^#user_allow_other$/user_allow_other/' /etc/fuse.conf
        else
            [[ -s /etc/fuse.conf && -n $(tail -c1 /etc/fuse.conf) ]] && echo >> /etc/fuse.conf
            echo user_allow_other >> /etc/fuse.conf
        fi
        # remove only reverts the setting when swizzin turned it on, an admin's own (mergerfs...) is kept
        touch /install/.rclone-allow-other
    fi
    echo_warn "user_allow_other is set in /etc/fuse.conf: every user can now mount FUSE filesystems other accounts read"
fi

echo_progress_start "Adding the rclone mount service of the master"
cat > /etc/systemd/system/rclone@.service << EOF
[Unit]
Description=rclonemount
After=network.target

[Service]
# keys-visible: a unit with hidden paths keeps its mount to itself, nobody would see the drive
# no-sandbox: the same
Type=simple
User=%i
Group=%i
ExecStartPre=-/bin/mkdir -p /home/%i/cloud/
ExecStart=/usr/bin/rclone mount gdrive: /home/%i/cloud/ \
  --user-agent='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/83.0.4103.61 Safari/537.36' \
  --config /home/%i/.config/rclone/rclone.conf \
  --use-mmap \
  --dir-cache-time 1h \
  --timeout 30s \
  --umask 002${allow_other} \
  --poll-interval=1h \
  --vfs-cache-mode writes \
  --vfs-read-chunk-size 1M \
  --vfs-read-chunk-size-limit 64M \
  --tpslimit 10
ExecStop=/usr/bin/fusermount3 -u /home/%i/cloud
Restart=on-failure
RestartSec=30
StartLimitInterval=60s
StartLimitBurst=3

[Install]
WantedBy=multi-user.target

EOF
echo_progress_done

touch /install/.rclone.lock
echo_success "Rclone installed"
master=$(_get_master_username)
echo_info "As ${master}, set up an rclone remote named \"gdrive\" (rclone config), then run sudo systemctl enable --now rclone@${master}.service"
if [[ -z $allow_other ]]; then
    echo_info "Only its own user can read the mount. To let Plex, Emby or Jellyfin read it (this stops the running mounts): box remove rclone && RCLONE_ALLOW_OTHER=yes box install rclone"
    if grep -qx 'user_allow_other' /etc/fuse.conf 2> /dev/null; then
        echo_warn "user_allow_other was already set in /etc/fuse.conf and is left as it is: every user can still mount FUSE filesystems other accounts read"
    fi
fi

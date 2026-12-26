#!/bin/bash
#
# swizzin Copyright (C) 2020 swizzin.ltd
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

case "$(_os_arch)" in
    amd64 | arm64) ;;
    *)
        echo_error "nzbhydra is only available for amd64 and arm64"
        exit 1
        ;;
esac

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra

username=$(_get_master_username)

apt_install unzip default-jre-headless

latest=$(github_release_asset theotherp/nzbhydra2 "linux.*$(_os_arch)|$(_os_arch).*linux")
if [[ -z $latest ]]; then
    echo_error "Could not find the latest NZBHydra release"
    exit 1
fi
latestversion=$(echo "$latest" | grep -oP 'v\d+\.\d+\.\d+')
echo_progress_start "Installing NZBHydra ${latestversion}"
nzbhydra_fetch "$latest" "$latestversion" "$username" || exit 1
# a folder left by an install that failed is replaced, its service stopped if it started
systemctl stop -q nzbhydra 2> /dev/null
if ! rm -rf /opt/nzbhydra2 || ! mv /opt/nzbhydra2.new /opt/nzbhydra2; then
    echo_error "Could not put NZBHydra in /opt/nzbhydra2, see ${log}"
    exit 1
fi
echo_progress_done

_as_user "${username}" mkdir -p "/home/${username}/.config/nzbhydra2" || {
    echo_error "Could not create NZBHydra2's config folder for ${username}"
    exit 1
}

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/nzbhydra.service << EOH2
[Unit]
Description=NZBHydra2 Daemon
Documentation=https://github.com/theotherp/nzbhydra2
After=network.target

[Service]
User=${username}
$(unit_sandbox full)
$(unit_hide_keys "$username")
Type=simple
# Set to the folder where you extracted the ZIP
WorkingDirectory=/opt/nzbhydra2


# NZBHydra stores its data in a "data" subfolder of its installation path
# To change that set the --datafolder parameter:
# --datafolder /path-to/datafolder
ExecStart=/opt/nzbhydra2/nzbhydra2wrapperPy3.py --nobrowser --datafolder /home/${username}/.config/nzbhydra2 --nopidfile

Restart=always

[Install]
WantedBy=multi-user.target
EOH2

# its port answers no other machine or local account until the install has set its login and address
firststart_offline nzbhydra 5076
systemctl enable -q --now nzbhydra 2>&1 | tee -a "$log"
echo_progress_done "Service installed and nzbhydra started"

echo_progress_start "Setting the NZBHydra login (the master's)"
# stopped only once its first start is over. Behind nginx too: other local accounts reach 127.0.0.1 without going
# through it
wait_http http://127.0.0.1:5076 300 || install_no_login nzbhydra NZBHydra nzbhydra
if ! nzbhydra_set_login "$username" "$(_get_user_password "$username")"; then
    nzbhydra_has_login "$username" || install_no_login nzbhydra NZBHydra nzbhydra
    echo_warn "NZBHydra keeps the login it already has: it could not be made the master's (see $log)"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    sleep 15
    bash /etc/swizzin/scripts/nginx/nzbhydra.sh || exit 1
    systemctl reload nginx
    echo_progress_done "Nginx configured"
else
    echo_info "Nzbhydra will run on port 5076"
fi
firststart_online nzbhydra
app_must_start NZBHydra nzbhydra _nzbhydra_answers

echo_success "Nzbhydra installed"
touch /install/.nzbhydra.lock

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

username=$(_get_master_username)

apt_install unzip default-jre-headless

latest=$(github_release_asset theotherp/nzbhydra2 "linux.*$(_os_arch)|$(_os_arch).*linux")
if [[ -z $latest ]]; then
    echo_error "Could not find the latest NZBHydra release"
    exit 1
fi
latestversion=$(echo $latest | grep -oP 'v\d+\.\d+\.\d+')
echo_progress_start "Installing NZBHydra ${latestversion}"
cd /opt || exit 1
mkdir nzbhydra2
cd nzbhydra2 || exit 1
wget --timeout=30 --tries=3 -O nzbhydra2.zip ${latest} >> ${log} 2>&1 || {
    echo_error "Could not download NZBHydra, see ${log}"
    exit 1
}
release_digest_ok nzbhydra2.zip "$latest" || {
    echo_error "The NZBHydra download did not pass its sha256 check, see ${log}"
    exit 1
}
unzip nzbhydra2.zip >> ${log} 2>&1 || {
    echo_error "Could not extract NZBHydra, see ${log}"
    exit 1
}
rm -f nzbhydra2.zip

chmod +x core nzbhydra2wrapperPy3.py
echo "$latestversion" > /opt/nzbhydra2/.swizzin_version
chown -R ${username}: /opt/nzbhydra2
echo_progress_done

_as_user "${username}" mkdir -p /home/${username}/.config/nzbhydra2 || {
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

# its port answers no other machine until the install has set its login and address
firststart_offline nzbhydra
systemctl enable -q --now nzbhydra 2>&1 | tee -a $log
echo_progress_done "Service installed and nzbhydra started"

#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra
echo_progress_start "Setting the NZBHydra login (the master's)"
# stopped only once its first start is over
if ! wait_http http://127.0.0.1:5076 120; then
    echo_warn "NZBHydra did not answer within 120 seconds"
fi
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if ! nzbhydra_set_login "$username" "$(_get_user_password "$username")"; then
    echo_warn "NZBHydra has no login of its own (see $log): box update sets it once NZBHydra has written its config, or set one in its Config > Authorization"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    sleep 15
    bash /usr/local/bin/swizzin/nginx/nzbhydra.sh
    systemctl reload nginx
    echo_progress_done "Nginx configured"
else
    echo_info "Nzbhydra will run on port 5076"
fi
firststart_online nzbhydra

echo_success "Nzbhydra installed"
touch /install/.nzbhydra.lock

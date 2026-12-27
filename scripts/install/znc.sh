#!/bin/bash
#
# ZNC Installer
#
# Originally written for QuickBox.io by liara
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

# settings-kept: znc.conf is written only when box remove kept none, the kept one is used as it is but for a port no longer free

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/znc
. /etc/swizzin/sources/functions/znc

# with no terminal and no kept config, the config written below gives the master's password to ZNC's admin: checked
# before anything is installed
if [[ ! -f /home/znc/.znc/configs/znc.conf && ! -t 0 ]]; then
    znc_user=$(_get_master_username)
    znc_pass=$(_get_user_password "$znc_user")
    if [[ -z $znc_pass ]]; then
        echo_error "No password found for ${znc_user}, ZNC's admin would have an empty one: run box install znc again in a terminal to answer ZNC's own questions"
        exit 1
    fi
fi

echo_progress_start "Creating system user for znc"
# a service account: no login shell. sudo -u, runuser -u and systemd start its commands without one
# kept by box remove with its config
id -u znc > /dev/null 2>&1 || useradd znc -m -s /usr/sbin/nologin
passwd znc -l >> "${log}" 2>&1
echo_progress_done

apt_install znc
echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/znc.service << ZNC
[Unit]
Description=ZNC, an advanced IRC bouncer
After=network-online.target
     
[Service]
# keys-visible: its own account, no user's keys are open to it
ExecStart=/usr/bin/znc -f
User=znc
$(unit_sandbox /home/znc)
Restart=always
     
[Install]
WantedBy=multi-user.target
ZNC
echo_progress_done

if [[ -f /home/znc/.znc/configs/znc.conf ]]; then
    # kept by box remove: its users, networks and certificate stay as they are
    echo_info "ZNC uses its kept configuration in /home/znc/.znc again"
    listener='/<Listener/,/<\/Listener>/ s/^(\s*Port\s*=\s*)'
    for kept in $(_as_user znc sed -nE "${listener}([0-9]+)\s*\$/\2/p" /home/znc/.znc/configs/znc.conf | sort -u); do
        znc_port=$(port_again "$kept" 10001 32001) || exit 1
        [[ $znc_port == "$kept" ]] || _as_user znc sed -i -E "${listener}${kept}\s*\$/\1${znc_port}/" /home/znc/.znc/configs/znc.conf || exit 1
    done
elif [[ -t 0 ]]; then
    echo_warn "ZNC configuration will now run. Please answer the following prompts"
    sleep 5
    sudo -H -u znc znc --makeconf
    killall -u znc znc > /dev/null 2>&1
    sleep 1
else
    # Nobody to answer --makeconf (unattended install, box run by a script): without a config ZNC does not start.
    # Write one: an SSL listener on a free port, the master as admin with the master password (salted SHA-256)
    echo_progress_start "Writing ZNC configuration"
    znc_port=${ZNC_PORT:-$(port 10001 32001)}
    znc_salt=$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c20)
    znc_hash=$(printf '%s%s' "$znc_pass" "$znc_salt" | sha256sum | cut -d' ' -f1)
    # the private key in znc.pem and the password hash: for the znc user only
    # shellcheck disable=SC2024 # root writes its own log: the app account must not
    (umask 077 && sudo -H -u znc mkdir -p /home/znc/.znc/configs && sudo -H -u znc znc --makepem >> "$log" 2>&1)
    (umask 077 && sudo -H -u znc tee /home/znc/.znc/configs/znc.conf > /dev/null) << ZNCCONF
Version = $(znc --version | grep -oP '^ZNC \K[0-9]+\.[0-9]+')
LoadModule = webadmin
<Listener l>
    Port = ${znc_port}
    IPv4 = true
    IPv6 = true
    SSL = true
</Listener>
<User ${znc_user}>
    Admin = true
    Nick = ${znc_user}
    AltNick = ${znc_user}_
    Ident = ${znc_user}
    LoadModule = chansaver
    LoadModule = controlpanel
    <Pass password>
        Method = SHA256
        Hash = ${znc_hash}
        Salt = ${znc_salt}
    </Pass>
</User>
ZNCCONF
    echo_progress_done "ZNC listens on port ${znc_port} (SSL), log in as ${znc_user} with the master password"
fi

if ! _as_user znc test -s /home/znc/.znc/configs/znc.conf; then
    echo_error "ZNC has no configuration, its questions were not answered to the end: it is not installed. Run box install znc again"
    exit 1
fi

# Check for LE cert, and copy it if available.
if [[ -f /install/.nginx.lock ]]; then
    le_znc_hook
fi

znc_jail_write
systemctl enable -q --now znc >> "$log" 2>&1
app_must_start ZNC znc unit_stays_up znc
_as_user znc grep Port /home/znc/.znc/configs/znc.conf | sed -e 's/^[ \t]*//' > /install/.znc.lock
_as_user znc grep SSL /home/znc/.znc/configs/znc.conf | sed -e 's/^[ \t]*//' >> /install/.znc.lock
echo_success "ZNC installed"

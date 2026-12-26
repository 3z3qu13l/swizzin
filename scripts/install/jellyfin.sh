#!/usr/bin/env bash
#
# authors: liara userdocs flying-sausages
#
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
########
######## Variables Start
########
#
# Source the global functions we require for this script.
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/ssl
. /etc/swizzin/sources/functions/ssl
#
# Get our some useful information from functions in the sourced utils script
username="$(_get_master_username)"

disable_rival_apps jellyfin emby-server

#
########
######## Variables End
########
#
########
######## Application script starts.
########
#
# Generate the ssl certificates using the sourced function.
create_self_ssl "${username}"
#
# Generate our NET core ssl format cert from the default certs created using the ssl function.
_as_user "${username}" openssl pkcs12 -export -nodes -out "/home/${username}/.ssl/${username}-self-signed.pfx" -inkey "/home/${username}/.ssl/${username}-self-signed.key" -in "/home/${username}/.ssl/${username}-self-signed.crt" -passout pass:
# Jellyfin reads the .pfx by ACL below: the master's group (media servers of older installs) gets neither
# it nor the key. setfacl, not chmod, which on a reinstall would close Jellyfin's ACL instead of the group
out=$(_as_user "${username}" setfacl -P -m g::- "/home/${username}/.ssl/${username}-self-signed.key" "/home/${username}/.ssl/${username}-self-signed.pfx" 2>&1) ||
    echo_warn "The private key in /home/${username}/.ssl stays readable by the group ${username}: $out"
#
# Create the required directories for this application.
mkdir -p /etc/jellyfin
chmod 755 /etc/jellyfin
#
# Create the network.xml. This is the applications network configuration file. As the folder's owner, jellyfin once it was
# installed: root would follow a link planted there. A kept one stays, but for the settings below: the ports Jellyfin
# listens on and the address nginx/jellyfin.sh sets go back to its defaults
_keep_user_conf "$(stat -c %U /etc/jellyfin)" /etc/jellyfin/network.xml RequireHttps CertificatePath CertificatePassword \
    BaseUrl PublicHttpsPort EnableHttps EnableUPnP EnableRemoteAccess InternalHttpPort InternalHttpsPort \
    LocalNetworkAddresses <<- CONFIG || exit 1
<?xml version="1.0" encoding="utf-8"?>
<NetworkConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
  <RequireHttps>true</RequireHttps>
  <CertificatePath>/home/${username}/.ssl/${username}-self-signed.pfx</CertificatePath>
  <CertificatePassword />
  <BaseUrl />
  <PublicHttpsPort>8920</PublicHttpsPort>
  <HttpServerPortNumber>8096</HttpServerPortNumber>
  <HttpsPortNumber>8920</HttpsPortNumber>
  <EnableHttps>true</EnableHttps>
  <PublicPort>8096</PublicPort>
  <EnableIPV6>false</EnableIPV6>
  <EnableIPV4>true</EnableIPV4>
  <IgnoreVirtualInterfaces>true</IgnoreVirtualInterfaces>
  <VirtualInterfaceNames>vEthernet*</VirtualInterfaceNames>
  <TrustAllIP6Interfaces>false</TrustAllIP6Interfaces>
  <PublishedServerUriBySubnet />
  <RemoteIPFilter />
  <IsRemoteIPFilterBlacklist>false</IsRemoteIPFilterBlacklist>
  <EnableUPnP>false</EnableUPnP>
  <EnableRemoteAccess>true</EnableRemoteAccess>
  <LocalNetworkSubnets />
  <LocalNetworkAddresses />
  <KnownProxies />
</NetworkConfiguration>
CONFIG

#
# Add the jellyfin official repository and key to our installation so we can use apt-get to install jellyfin.
apt_key_install "https://repo.jellyfin.org/$(_os_distro)/jellyfin_team.gpg.key" /usr/share/keyrings/jellyfin-archive-keyring.gpg || {
    echo_error "The Jellyfin signing key could not be downloaded"
    exit 1
}
echo "deb [signed-by=/usr/share/keyrings/jellyfin-archive-keyring.gpg arch=$(_os_arch)] https://repo.jellyfin.org/$(_os_distro) $(_os_codename) main" > /etc/apt/sources.list.d/jellyfin.list
apt_pin_origin jellyfin repo.jellyfin.org 'jellyfin*'
#
# install jellyfin (it pulls its own jellyfin-ffmpeg) using apt functions.
apt_update #forces apt refresh
# before its first start: an admin found later, unless swizdb already says so, comes from an earlier install
grep -qs '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /etc/jellyfin/system.xml || swizdb set jellyfin/new yes
# the package starts it: its wizard answers no other machine or local account until the master is its admin
firststart_offline jellyfin 8096 8920
apt_install jellyfin

#
# Jellyfin reads its certificate, and nothing else of the home
out=$(_media_acl jellyfin "/home/${username}/.ssl" rX 2>&1) || echo_warn "Jellyfin cannot read its certificate in /home/${username}/.ssl: $out"
#

chown -h jellyfin:jellyfin /etc/jellyfin/network.xml
chown jellyfin:adm /etc/jellyfin
#
# Restarted to read its certificate through the ACL above, which needs the jellyfin account the package makes. Enabled
# too: after a box remove that kept the library, the package would leave it disabled
systemctl -q enable "jellyfin.service"
# the package started it: a Jellyfin still on its first start ignores the stop, and systemd kills it 15 s later. Its
# startup server answers HTTP like the real one, so wait for the "Startup complete" line of this run
if systemctl -q is-active jellyfin; then
    jellyfin_run=$(systemctl show -p InvocationID --value jellyfin)
    timeout 180 bash -c "until journalctl -q _SYSTEMD_INVOCATION_ID=$jellyfin_run | grep -q 'Startup complete'; do sleep 1; done" ||
        echo "Jellyfin logged no Startup complete within 180 seconds" >> "$log"
fi
systemctl -q restart "jellyfin.service"
#shellcheck source=sources/functions/jellyfin
. /etc/swizzin/sources/functions/jellyfin
jellyfin_finish_wizard || install_no_login jellyfin Jellyfin jellyfin
# stopped before the drop-in goes: a restart right after the nginx script's start waits for its stop timeout, then kills it
systemctl stop jellyfin
firststart_online jellyfin
#
# after the wizard: /jellyfin has no site password, and nginx reaches Jellyfin from 127.0.0.1
if [[ -f /install/.nginx.lock ]]; then
    #shellcheck source=sources/functions/nginx
    . /etc/swizzin/sources/functions/nginx
    bash /etc/swizzin/scripts/nginx/jellyfin.sh || exit 1
    if nginx_config_ok; then
        systemctl reload nginx
    else
        echo_warn "nginx refused its config (above) and was not reloaded: fix it, then run systemctl reload nginx"
    fi
else
    echo_info "Jellyfin will run on port 8920"
fi
systemctl start jellyfin
#
# This file is created after installation to prevent reinstalling. You will need to remove the app first which deletes this file.
touch /install/.jellyfin.lock
#
echo_success "Jellyfin installed"
echo_info "Jellyfin reads none of your folders yet. For each library folder, run: box media-access jellyfin <folder>"

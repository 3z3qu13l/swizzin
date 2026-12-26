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
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/jellyfin
. /etc/swizzin/sources/functions/jellyfin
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
# Create the required directories for this application.
mkdir -p /etc/jellyfin
chmod 755 /etc/jellyfin
# jellyfin once it was installed: what goes there is written as it, as root would follow a link planted there
owner=$(stat -c %U /etc/jellyfin)
#
# Its own copy of the certificate, in the format .NET reads: Jellyfin gets nothing of the home
_as_user "${username}" openssl pkcs12 -export -inkey "/home/${username}/.ssl/${username}-self-signed.key" -in "/home/${username}/.ssl/${username}-self-signed.crt" -passout pass: 2>> "$log" |
    _write_user_file "$owner" "$jellyfin_pfx"
if ! _as_user "$owner" test -s "$jellyfin_pfx"; then
    echo_error "Could not write Jellyfin's certificate, ${jellyfin_pfx} (see $log)"
    exit 1
fi
#
# Create the network.xml. This is the applications network configuration file. A kept one stays, but for the settings
# below: the ports Jellyfin listens on and the address nginx/jellyfin.sh sets go back to these
_keep_user_conf "$owner" "$jellyfin_xml" RequireHttps CertificatePath CertificatePassword \
    BaseUrl PublicHttpsPort EnableHttps EnableUPnP EnableRemoteAccess InternalHttpPort InternalHttpsPort \
    LocalNetworkAddresses <<- CONFIG || exit 1
<?xml version="1.0" encoding="utf-8"?>
<NetworkConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
  <RequireHttps>true</RequireHttps>
  <CertificatePath>${jellyfin_pfx}</CertificatePath>
  <CertificatePassword />
  <BaseUrl />
  <PublicHttpsPort>8920</PublicHttpsPort>
  <InternalHttpPort>8096</InternalHttpPort>
  <InternalHttpsPort>8920</InternalHttpsPort>
  <EnableHttps>true</EnableHttps>
  <PublicHttpPort>8096</PublicHttpPort>
  <EnableIPv6>false</EnableIPv6>
  <EnableIPv4>true</EnableIPv4>
  <IgnoreVirtualInterfaces>true</IgnoreVirtualInterfaces>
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
apt_repo_add jellyfin Jellyfin "https://repo.jellyfin.org/$(_os_distro)/jellyfin_team.gpg.key" /usr/share/keyrings/jellyfin-archive-keyring.gpg \
    /etc/apt/sources.list.d/jellyfin.list "https://repo.jellyfin.org/$(_os_distro) $(_os_codename) main" 'jellyfin*' || exit 1
#
# install jellyfin (it pulls its own jellyfin-ffmpeg) using apt functions.
# before its first start: an admin found later, unless swizdb already says so, comes from an earlier install
grep -qs '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /etc/jellyfin/system.xml || swizdb set jellyfin/new yes
# the package starts it: its wizard answers no other machine or local account until the master is its admin
firststart_offline jellyfin 8096 8920
apt_install jellyfin

chown -h jellyfin:jellyfin "$jellyfin_xml" "$jellyfin_pfx"
chown jellyfin:adm /etc/jellyfin
#
# Restarted to read its certificate, root's until the package made the jellyfin account. Enabled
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
jellyfin_finish_wizard || install_no_login jellyfin Jellyfin
# stopped before the drop-in goes: a restart right after the nginx script's start waits for its stop timeout, then kills it
systemctl stop jellyfin
firststart_online jellyfin
#
# after the wizard: /jellyfin has no site password, and nginx reaches Jellyfin from 127.0.0.1
nginx_app_setup jellyfin Jellyfin || echo_info "Jellyfin will run on port 8920"
systemctl start jellyfin
app_must_start Jellyfin jellyfin wait_http "$(_jellyfin_api)/System/Info/Public" 300 -fk
#
# This file is created after installation to prevent reinstalling. You will need to remove the app first which deletes this file.
touch /install/.jellyfin.lock
#
echo_success "Jellyfin installed"
echo_info "Jellyfin reads none of your folders yet. For each library folder, run: box media-access jellyfin <folder>"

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

active=()
for rival in emby-server; do
    if [[ $(systemctl is-active "$rival") == "active" ]]; then
        active+=("$rival")
    fi
done

if [[ ${#active[@]} -gt 0 ]]; then
    case ${JELLYFIN_DISABLE_OTHER,,} in
        yes | no) JELLYFIN_DISABLE_OTHER=${JELLYFIN_DISABLE_OTHER,,} ;;
        "")
            echo_info "Jellyfin and Emby cannot be active at the same time.\nDo you want to disable ${active[*]} and continue with the installation?\nDon't worry, your install will remain"
            if ask "Do you want to disable ${active[*]}?" Y; then
                JELLYFIN_DISABLE_OTHER=yes
            fi
            ;;
        *) echo_warn "JELLYFIN_DISABLE_OTHER must be yes or no; \"$JELLYFIN_DISABLE_OTHER\" is read as no" ;;
    esac
    if [[ $JELLYFIN_DISABLE_OTHER == "yes" ]]; then
        echo_progress_start "Disabling service"
        systemctl disable -q --now "${active[@]}" >> "${log}" 2>&1
        echo_progress_done
    else
        echo_error "${active[*]} running; set JELLYFIN_DISABLE_OTHER=yes to disable it and install Jellyfin"
        exit 1
    fi
fi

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
# Generate our NET core ssl format cert from the default certs created using the ssl function and give it the required permissions.
openssl pkcs12 -export -nodes -out "/home/${username}/.ssl/${username}-self-signed.pfx" -inkey "/home/${username}/.ssl/${username}-self-signed.key" -in "/home/${username}/.ssl/${username}-self-signed.crt" -passout pass:
chown "${username}:${username}" -R "/home/${username}/.ssl"
chmod -R g+r "/home/${username}/.ssl"
#
# Create the required directories for this application.
mkdir -p /etc/jellyfin
chmod 755 /etc/jellyfin
#
# Create the network.xml. This is the applications network configuration file.
cat > /etc/jellyfin/network.xml <<- CONFIG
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
#
# install jellyfin (it pulls its own jellyfin-ffmpeg) using apt functions.
apt_update #forces apt refresh
apt_install jellyfin

#
# Jellyfin reads its certificate, and nothing else of the home
out=$(_media_acl jellyfin "/home/${username}/.ssl" rX 2>&1) || echo_warn "Jellyfin cannot read its certificate in /home/${username}/.ssl: $out"
#

chown jellyfin:jellyfin /etc/jellyfin/network.xml
chown jellyfin:adm /etc/jellyfin
#
# Configure the nginx proxypass using positional parameters.
if [[ -f /install/.nginx.lock ]]; then
    bash /usr/local/bin/swizzin/nginx/jellyfin.sh
    systemctl -q restart nginx.service
else
    echo_info "Jellyfin will run on port 8920"
fi
#
# Restart the jellyfin service to make sure our changes take effect
systemctl -q restart "jellyfin.service"
#shellcheck source=sources/functions/jellyfin
. /etc/swizzin/sources/functions/jellyfin
if systemctl -q is-active jellyfin; then
    jellyfin_finish_wizard
else
    echo_warn "Jellyfin is not running: once it is, run box update to close its first-run wizard"
fi
#
# This file is created after installation to prevent reinstalling. You will need to remove the app first which deletes this file.
touch /install/.jellyfin.lock
#
echo_success "Jellyfin installed"
echo_info "Jellyfin reads none of your folders yet. For each library folder, run: box media-access jellyfin <folder>"
#
exit

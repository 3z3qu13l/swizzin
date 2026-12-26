#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
mapfile -t users < <(_get_user_list)
# the users' keys stay unless the master asks; WIREGUARD_PURGE=yes answers without a question
purge=
ask_purge wireguard "Delete the users' WireGuard keys and client configs in ~/.wireguard?" && purge=1
for u in "${users[@]}"; do
    systemctl disable --now -q "wg-quick@wg$(id -u "$u")"
    rm -f "/etc/wireguard/wg$(id -u "$u").conf"
    [[ -n $purge ]] && rm_as_user "$u" "/home/$u/.wireguard"
done
[[ -z $purge ]] && echo_info "The users' WireGuard keys stay in ~/.wireguard: a new install uses them again, so their client configs keep working"

# only swizzin's tunnels are gone: the admin's own ones stay, and with them the folder
if [[ $(swizdb get wireguard/created-dir 2> /dev/null) == yes ]]; then
    rmdir /etc/wireguard 2>> "$log" || echo_info "/etc/wireguard stays: it holds tunnels that swizzin did not create"
    swizdb clear wireguard/created-dir
fi

echo_progress_start "Removing the wireguard IP forwarding setting"
rm -f /etc/sysctl.d/60-swizzin-wireguard.conf
# Docker, LXC and libvirt turn forwarding on at runtime, without a sysctl file, and their containers need it
for bin in dockerd containerd podman lxc-start lxd incus libvirtd k3s kubelet; do
    command -v "$bin" > /dev/null && keep_forwarding=$bin
done
if [[ -n $keep_forwarding ]]; then
    echo_warn "IP forwarding stays on because $keep_forwarding is installed"
else
    # off, then the system's own sysctl files apply again in case one of them turns it on
    sysctl -q -w net.ipv4.ip_forward=0
    sysctl -q --system > /dev/null 2>&1
    if [[ $(sysctl -n net.ipv4.ip_forward) == 0 ]]; then
        echo_info "IP forwarding is now off. If something else on this server routes traffic, turn it back on in /etc/sysctl.d"
    fi
fi
echo_progress_done

apt_remove_added wireguard/packages "WireGuard's packages stay: this install did not record which ones swizzin added. If nothing else uses them: apt purge wireguard wireguard-tools qrencode"

rm /install/.wireguard.lock

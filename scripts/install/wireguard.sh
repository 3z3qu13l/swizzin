#!/bin/bash
# Guard yer wires with wireguard vpn
# Author: liara
# swizzin Copyright (C) 2018 swizzin.ltd
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

function _defiface_confirm() {
    echo_query "Setup has detected that $defiface is your main interface, is this correct?" ""
    select yn in "yes" "no"; do
        case $yn in
            yes)
                wgiface=$defiface
                break
                ;;
            no)
                _selectiface
                break
                ;;
            *) ;;
        esac
    done
}

function _selectiface() {
    echo_query "Please choose the correct interface from the following list:" ""
    select seliface in "${IFACES[@]}"; do
        case $seliface in
            *)
                wgiface=$seliface
                break
                ;;
        esac
    done
}

function _install_wg() {

    PKGS=(wireguard qrencode iptables)

    for pkg in "${PKGS[@]}" wireguard-tools; do
        check_installed "$pkg" || wg_added+=("$pkg")
    done
    apt_update
    apt_install --recommends "${PKGS[@]}"

    if [[ ! -d /etc/wireguard ]]; then
        mkdir /etc/wireguard
    fi

    chown root:root /etc/wireguard
    chmod 700 /etc/wireguard

    # shellcheck disable=SC2154 # log is exported by globals.sh
    if ! modprobe wireguard >> "$log" 2>&1; then
        echo_error "Could not modprobe Wireguard, script will now terminate."
        echo_info "Please ensure a kernel headers package is installed that matches the currently running kernel.
Currently running kernel:
$(uname -r)
Installed kernel headers: 
$(dpkg -l | awk '{print $2}' | grep headers | grep amd64 | grep -v linux-headers-amd64 | sed 's/^/  '/g)

You may be able to resolve this error with \`apt install linux-headers-$(uname -r)\` or a system reboot. If you are using a custom kernel, your package names may differ.
Please consult the swizzin log for further info if required."
        return 1
    fi
    systemctl daemon-reload -q
    echo_progress_done

    # its own file so box remove can drop it, and trixie no longer reads /etc/sysctl.conf at boot
    echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/60-swizzin-wireguard.conf
    sysctl -q -p /etc/sysctl.d/60-swizzin-wireguard.conf >> "$log" 2>&1
}

# _undo_wg: takes back what this run added, so a failed install leaves the admin's own WireGuard, packages and IP
# forwarding as they were
function _undo_wg() {
    local id
    for id in "${wg_written[@]}"; do
        systemctl disable --now -q "wg-quick@wg${id}" 2>> "$log"
        rm -f "/etc/wireguard/wg${id}.conf"
    done
    [[ -n $wg_dir_before ]] || rmdir /etc/wireguard 2>> "$log"
    rm -f /etc/sysctl.d/60-swizzin-wireguard.conf /install/.wireguard.lock
    [[ $wg_forward_before == 0 ]] && sysctl -q -w net.ipv4.ip_forward=0
    sysctl -q --system > /dev/null 2>&1
    ((${#wg_added[@]})) && apt_remove "${wg_added[@]}"
}

# _wg_hooks <uid>: prints the PostUp and PostDown lines of wg<uid>. The tunnel goes out to the Internet, never into another
# one (wg+, the admin's own included), but the one the server itself goes out through, and nothing opens a connection
# into it, a tunnel without these rules included: the users' devices are at addresses anyone can work out. For the same
# reason only the user, and the system's accounts, open one to their device from this server
function _wg_hooks() {
    local tunnel=wg$1 hook add first range out
    for hook in PostUp PostDown; do
        add=-A first=-I
        [[ $hook == PostDown ]] && add=-D first=-D
        echo "$hook = iptables $first FORWARD -o $tunnel -m conntrack --ctstate NEW -j DROP"
        echo "$hook = iptables $first FORWARD -i $tunnel -o wg+ -j DROP"
        # above the two others: a second device the admin added to the tunnel, and that way out
        for out in "$tunnel" "$wgiface"; do
            [[ $out != wg* ]] || echo "$hook = iptables $first FORWARD -i $tunnel -o $out -j ACCEPT"
        done
        for range in "1000-$(($1 - 1))" "$(($1 + 1))-4294967294"; do
            # wg1000: no account below it
            [[ $range == 1000-999 ]] || echo "$hook = iptables $first OUTPUT -o $tunnel -m conntrack --ctstate NEW -m owner --uid-owner $range -j REJECT"
        done
        echo "$hook = iptables $add FORWARD -i $tunnel -j ACCEPT"
        echo "$hook = iptables $add FORWARD -i $tunnel -o $wgiface -m state --state RELATED,ESTABLISHED -j ACCEPT"
        echo "$hook = iptables $add FORWARD -i $wgiface -o $tunnel -m state --state RELATED,ESTABLISHED -j ACCEPT"
        echo "$hook = iptables -t nat $add POSTROUTING -o $wgiface -s ${subnet}0/24 -j SNAT --to-source $ip"
    done
}

function _mkconf_wg() {
    local uid port subnet
    uid=$(id -u "$u")
    # the port is 50000 + uid, as 5<uid> gave for older installs, and must stay under 65536
    if ((uid < 1000 || uid > 15535)); then
        echo_error "WireGuard needs a uid from 1000 to 15535, $u has $uid: Wireguard is not set up for $u"
        return 1
    fi
    port=$((50000 + uid))
    [[ -n $(ss -Hnul "sport = :$port") ]] &&
        echo_warn "UDP port $port, WireGuard's for $u, is already in use, likely by a Transmission peer port given before box skipped it: wg$uid cannot start until that port changes"
    # older installs gave 10.<uid without its last digit>.<last digit>: kept below 2560, where it is a valid
    # address. Above, 10.<uid / 256>.<uid % 256>, from 10.10 to 10.60: never one of those
    if ((uid < 2560)); then
        subnet=10.$((uid / 10)).$((uid % 10)).
    else
        subnet=10.$((uid / 256)).$((uid % 256)).
    fi
    echo_progress_start "Configuring Wireguard for $u"

    # keys a box remove kept are used again: the user's client config keeps working
    serverpriv=$(_as_user "$u" cat "/home/$u/.wireguard/server/wg${uid}.key" 2> /dev/null)
    serverpub=$(wg pubkey <<< "$serverpriv" 2> /dev/null) || { serverpriv=$(wg genkey) && serverpub=$(wg pubkey <<< "$serverpriv"); }
    peerpriv=$(_as_user "$u" cat "/home/$u/.wireguard/client/$u.key" 2> /dev/null)
    peerpub=$(wg pubkey <<< "$peerpriv" 2> /dev/null) || { peerpriv=$(wg genkey) && peerpub=$(wg pubkey <<< "$peerpriv"); }

    # 700 folders keep the keys private whatever mode tee gives the files
    if ! _as_user "$u" mkdir -p -m 700 /home/"$u"/.wireguard /home/"$u"/.wireguard/{server,client} >> "$log" 2>&1 ||
        ! _as_user "$u" chmod 700 /home/"$u"/.wireguard /home/"$u"/.wireguard/{server,client} >> "$log" 2>&1; then
        echo_error "$u cannot create /home/$u/.wireguard (a home owned by root, such as an SFTP chroot?): Wireguard is not set up for $u"
        return 1
    fi
    echo "$serverpriv" | _as_user "$u" tee "/home/$u/.wireguard/server/wg$(id -u "$u").key" > /dev/null
    echo "$serverpub" | _as_user "$u" tee "/home/$u/.wireguard/server/wg$(id -u "$u").pub" > /dev/null
    echo "$peerpriv" | _as_user "$u" tee "/home/$u/.wireguard/client/$u.key" > /dev/null
    echo "$peerpub" | _as_user "$u" tee "/home/$u/.wireguard/client/$u.pub" > /dev/null

    wg_written+=("$(id -u "$u")")
    # it holds the server's private key
    install -m 600 /dev/null "/etc/wireguard/wg$(id -u "$u").conf"
    cat > "/etc/wireguard/wg$(id -u "$u").conf" << EOWGS
[Interface]
Address = ${subnet}1
SaveConfig = true
$(_wg_hooks "$uid")
ListenPort = $port
PrivateKey = $serverpriv

[Peer]
PublicKey = $peerpub
AllowedIPs = ${subnet}2/32
EOWGS

    _as_user "$u" tee "/home/$u/.wireguard/$u.conf" > /dev/null << EOWGC
[Interface]
# The server only carries IPv4. The fd53: address and ::/0 below send IPv6 into the tunnel too, which stops it there:
# else it would leave beside the VPN, with your real address. If your device has IPv6 turned off and the VPN does not
# start, take both away
Address = ${subnet}2/24, fd53:7769:7a7a::2/128
PrivateKey = $peerpriv
ListenPort = 21841
# The DNS value may be changed if you have a personal preference
DNS = 1.1.1.1
# Uncomment this line if you are having issues with DNS leak
#BlockDNS = true


[Peer]
PublicKey = $serverpub
Endpoint = $ip:$port
AllowedIPs = 0.0.0.0/0, ::/0

# This is for if you're behind a NAT and
# want the connection to be kept alive.
#PersistentKeepalive = 25
EOWGC

    if systemctl enable -q --now "wg-quick@wg$(id -u "$u")" >> "$log" 2>&1; then
        echo_progress_done "Enabled for $u (wg$(id -u "$u")). Config stored in /home/$u/.wireguard/$u.conf"
    else
        echo_error "Configuration for $u failed: wg-quick@wg$(id -u "$u") did not start (journalctl -u wg-quick@wg$(id -u "$u"))"
        return 1
    fi
}

# shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

ip=$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')
if [[ -f /install/.wireguard.lock ]]; then
    wgiface=$(cat /install/.wireguard.lock)
fi
if [[ -z $wgiface && -n $WIREGUARD_INTERFACE ]]; then
    # it goes into the iptables rules root runs: a name of this server only
    if [[ ! $WIREGUARD_INTERFACE =~ ^[A-Za-z0-9._-]+$ ]] || ! ip link show dev "$WIREGUARD_INTERFACE" > /dev/null 2>&1; then
        echo_error "WIREGUARD_INTERFACE=${WIREGUARD_INTERFACE} is not a network interface of this server"
        exit 1
    fi
    wgiface=$WIREGUARD_INTERFACE
fi
if [[ -z $wgiface ]]; then
    defiface=$(route | grep '^default' | grep -o '[^ ]*$')
    mapfile -t IFACES < <(ip link show | grep -i broadcast | grep UP | grep qlen | cut -d: -f 2 | cut -d@ -f 1 | sed -e 's/ //g')
    _defiface_confirm
    # no terminal: select reads nothing and leaves it empty
    if [[ -z $wgiface ]]; then
        echo_error "No network interface was chosen for WireGuard: without a terminal, set WIREGUARD_INTERFACE to one of: ${IFACES[*]}"
        exit 1
    fi
    if [[ -f /install/.wireguard.lock ]]; then echo "$wgiface" > /install/.wireguard.lock; fi
fi

#When a new user is being installed
if [[ -n $1 ]]; then
    u=$1
    _mkconf_wg || exit 1
    exit 0
fi

wg_added=() wg_written=()
[[ -d /etc/wireguard ]] && wg_dir_before=1
wg_forward_before=$(sysctl -n net.ipv4.ip_forward)
_install_wg || {
    _undo_wg
    exit 1
}
echo "$wgiface" > /install/.wireguard.lock

mapfile -t users < <(_get_user_list)
started=
for u in "${users[@]}"; do
    _mkconf_wg && started=1
done
if [[ -z $started ]]; then
    echo_error "No user's WireGuard tunnel started: WireGuard is not installed (see $log)"
    _undo_wg
    exit 1
fi
# for box remove: what the admin had before swizzin stays, and iptables, which fail2ban may ban with
swizdb set wireguard/packages "$(printf '%s\n' "${wg_added[@]}" | grep -vx iptables | xargs)"
[[ -n $wg_dir_before ]] || swizdb set wireguard/created-dir yes
masteruser=$(_get_master_username)
echo_success "Wireguard installed"
echo_info "Configuration QR code can be generated with the following command:\nqrencode -t ansiutf8 < /home/$masteruser/.wireguard/$masteruser.conf"

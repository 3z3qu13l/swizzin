#!/bin/bash
# netronome installer, for the master only
# soup 2025 for Swizzin

#shellcheck source=sources/functions/netronome
. /etc/swizzin/sources/functions/netronome
#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

# shellcheck disable=SC2034 # read by sources/functions/peruser
{
    peruser_ports=(10000 10200 port server)
    peruser_exec="/usr/bin/netronome --config=/home/%i/.config/netronome/config.toml serve"
    peruser_writes=(/home/%i/.config/netronome)
    peruser_unit_extra=$'AmbientCapabilities=CAP_NET_RAW\nCapabilityBoundingSet=CAP_NET_RAW'
    peruser_path=/netronome
}

# shellcheck disable=SC2154 # host and port are peruser_install's
_peruser_conf() {
    cat << CFG
# Netronome Configuration

[database]
type = "sqlite"
path = "netronome.db"

[server]
host = "${host}"
port = ${port}
base_url = "/netronome"

[logging]
level = "warn"  # trace, debug, info, warn, error, fatal, panic

[speedtest]
timeout = 30

[speedtest.iperf]
test_duration = 10
parallel_conns = 4

[session]
session_secret = "$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c32)"
CFG
}

_peruser_account() {
    local command=change-password
    [[ $1 == create ]] && command=create-user
    _as_user "$2" /usr/bin/netronome --config "/home/$2/.config/netronome/config.toml" "$command" "$2"
}

apt_install iperf3
peruser_install netronome "$(_get_master_username)"

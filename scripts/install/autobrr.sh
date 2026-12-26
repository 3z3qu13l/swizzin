#!/bin/bash
# autobrr installer, or its instance for one user (box adduser): autobrr.sh [<user>]
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/autobrr
. /etc/swizzin/sources/functions/autobrr
#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

# shellcheck disable=SC2034 # read by sources/functions/peruser
{
    peruser_ports=(10000 12000 port)
    peruser_exec="/usr/bin/autobrr --config=/home/%i/.config/autobrr/"
    peruser_path=/
}

# shellcheck disable=SC2154 # user, host and port are peruser_install's
_peruser_conf() {
    # its default (legacy) base URL mode only works behind a proxy that strips /autobrr/: the root on its own port
    local base_url=/
    [[ $host == 127.0.0.1 ]] && base_url=/autobrr/
    cat << CFG
# config.toml
# Hostname / IP
#
# Default: "localhost"
#
host = "${host}"
# Port
#
# Default: 8989
#
port = ${port}
# Base url
# Set custom baseUrl eg /autobrr/ to serve in subdirectory.
# Not needed for subdomain, or by accessing with the :port directly.
#
# Optional
#
baseUrl = "${base_url}"
# autobrr logs file
# If not defined, logs to stdout
#
# Optional
#
logPath = "/home/${user}/.config/autobrr/logs/autobrr.log"
# Log level
#
# Default: "DEBUG"
#
# Options: "ERROR", "DEBUG", "INFO", "WARN"
#
logLevel = "DEBUG"

# Session secret
#
sessionSecret = "$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
CFG
}

_peruser_account() {
    local command=change-password
    [[ $1 == create ]] && command=create-user
    _as_user "$2" /usr/bin/autobrrctl --config "/home/$2/.config/autobrr" "$command" "$2"
}

[[ -z $1 ]] || peruser_adduser autobrr "$1"
readarray -t users < <(_get_user_list)
peruser_install autobrr "${users[@]}"

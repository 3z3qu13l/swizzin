#!/bin/bash
# qui installer, or its instance for one user (box adduser): qui.sh [<user>]
# soup 2025 for Swizzin

#shellcheck source=sources/functions/qui
. /etc/swizzin/sources/functions/qui
#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

# shellcheck disable=SC2034 # read by sources/functions/peruser
{
    peruser_ports=(10300 10500 port)
    peruser_exec="/usr/bin/qui serve --config-dir=/home/%i/.config/qui/"
    peruser_path=/qui/
}

# shellcheck disable=SC2154 # host and port are peruser_install's
_peruser_conf() {
    cat << CFG
# qui Configuration
host = "${host}"
port = ${port}
baseUrl = "/qui/"
level = "INFO"  # ERROR, DEBUG, INFO, WARN, TRACE
sessionSecret = "$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c32)"
CFG
}

_peruser_account() {
    local command=change-password
    [[ $1 == create ]] && command=create-user
    _as_user "$2" /usr/bin/qui "$command" --config-dir "/home/$2/.config/qui/" --username "$2"
}

# checked before anything is written: qui would start with no account
_peruser_password_ok() {
    qui_password_ok "$2" && return 0
    echo_warn "qui cannot take a password with a space from a script: qui is not set up for $1. Give $1 one without (box chpasswd $1), then run, in a root shell: . /etc/swizzin/sources/globals.sh && bash /usr/local/bin/swizzin/install/qui.sh $1"
    return 1
}

[[ -z $1 ]] || peruser_adduser qui "$1"
readarray -t users < <(_get_user_list)
peruser_install qui "${users[@]}"

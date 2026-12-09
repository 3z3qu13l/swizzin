#!/bin/bash
# box chpasswd now writes shinkro's password hash with argon2, which shinkro installs from master never had

[[ -f /install/.shinkro.lock ]] || exit 0

#shellcheck source=sources/functions/shinkro
. /etc/swizzin/sources/functions/shinkro
check_installed argon2 || {
    echo_progress_start "Installing argon2 for shinkro passwords"
    shinkro_deps
    echo_progress_done
}

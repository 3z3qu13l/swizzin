#!/bin/bash
# shinkro remover
# 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
remove_peruser_app shinkro

# No other swizzin app uses argon2: it goes only when shinkro brought it (shinkro_deps)
if [[ $(swizdb get shinkro/argon2 2> /dev/null) == 1 ]]; then
    apt_remove argon2
    swizdb clear shinkro/argon2
elif check_installed argon2; then
    echo_info "argon2 stays installed: swizzin cannot tell whether shinkro brought it. Remove it with apt purge argon2 if nothing else needs it"
fi

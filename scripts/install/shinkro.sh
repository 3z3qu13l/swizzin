#!/bin/bash
# shinkro installer, for the master only
# 2025 for Swizzin

#shellcheck source=sources/functions/shinkro
. /etc/swizzin/sources/functions/shinkro
#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

# shellcheck disable=SC2034 # read by sources/functions/peruser
{
    peruser_ports=(10000 12000 Port)
    peruser_exec="/usr/bin/shinkro --config=/home/%i/.config/shinkro/"
    peruser_writes=(/home/%i/.config/shinkro)
    peruser_path=/shinkro/
}

# shellcheck disable=SC2154 # user, host and port are peruser_install's
_peruser_conf() {
    cat << CFG
Host = "${host}"
Port = ${port}
BaseUrl = "/shinkro/"
SessionSecret = "$(openssl rand -hex 16)"
EncryptionKey = "$(openssl rand -hex 32)"
LogLevel = "INFO"
LogPath = "/home/${user}/.config/shinkro/logs/shinkro.log"
LogMaxSize = 50
LogMaxBackups = 3
CheckForUpdates = true
CFG
}

shinkro_deps
peruser_install shinkro "$(_get_master_username)"

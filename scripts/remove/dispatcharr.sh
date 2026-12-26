#!/bin/bash
# Dispatcharr remover; ffmpeg stays, other apps use it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

user=$(_get_master_username)
datadir=$(_dispatcharr_datadir)
remove_unit dispatcharr dispatcharr-redis
rm_if_exists "$dispatcharr_dir"
if [[ -f $dispatcharr_nginx_conf ]]; then
    rm -f "$dispatcharr_nginx_conf"
    nginx_reload
fi
swizdb clear dispatcharr/nginx-port
if [[ $(swizdb get dispatcharr/data-mountpoint) == yes ]]; then
    rmdir /data 2> /dev/null
    swizdb clear dispatcharr/data-mountpoint
fi

# the channels, lists, recordings and database stay unless the master asks; DISPATCHARR_PURGE=yes answers without a question
if ask_purge dispatcharr "Delete Dispatcharr's database, recordings and files in ${datadir}?"; then
    purge=yes
    rm_as_user "$user" "$datadir"
    rm -f "$dispatcharr_xc_file"
    if command -v psql > /dev/null; then
        runuser -u postgres -- dropdb --if-exists "$dispatcharr_db" >> "$log" 2>&1 || echo_warn "Could not drop the PostgreSQL database ${dispatcharr_db} (see $log)"
        # the master's role only if the install created it, and unless it owns something else
        if [[ $(swizdb get dispatcharr/pg-role) == yes ]] && runuser -u postgres -- dropuser --if-exists "$user" >> "$log" 2>&1; then
            swizdb clear dispatcharr/pg-role
        fi
    fi
else
    echo_info "Dispatcharr's data stays in ${datadir} and its PostgreSQL database ${dispatcharr_db}: a new install uses them again"
fi

# the packages the install added; PostgreSQL only with its database gone and nothing else in it, and kept on the
# list otherwise, for a later remove
kept=()
for pkg in $(swizdb get dispatcharr/packages); do
    case $pkg in
        redis-server | redis-tools)
            # the package's own Redis was off since the install, and Dispatcharr's is stopped: one that runs or is
            # enabled (redis-server, an instance of redis-server@) is someone else's
            if systemctl -q is-enabled redis-server 2> /dev/null || pgrep -x redis-server > /dev/null ||
                [[ -n $(systemctl list-unit-files --state=enabled --no-legend 'redis-server@?*.service' 2> /dev/null) ]]; then
                echo_info "${pkg} stays: the server's own Redis was turned on since Dispatcharr's install. To remove it with its data: apt-get purge ${pkg}"
                kept+=("$pkg")
            elif needed=$(apt_dependants redis-server redis-tools) && [[ -n $needed ]]; then
                echo_info "${pkg} stays: ${needed//$'\n'/, } needs it. To remove all of them: apt-get purge ${pkg}"
                kept+=("$pkg")
            else
                apt_remove --purge "$pkg"
            fi
            ;;
        postgresql)
            # a failed query (PostgreSQL stopped) must not read as "no other database"
            if [[ $purge != yes ]] || ! others=$(runuser -u postgres -- psql -tAq <<< "SELECT datname FROM pg_database WHERE datname NOT IN ('postgres', 'template0', 'template1')" 2>> "$log") ||
                [[ -n $others ]] || (($(pg_lsclusters -h | wc -l) > 1)); then
                [[ $purge == yes ]] && echo_info "PostgreSQL stays: it holds other databases or clusters, or did not answer (see $log)"
                kept+=("$pkg")
                continue
            fi
            mapfile -t pg < <(dpkg-query -W -f '${db:Status-Status} ${Package}\n' 'postgresql*' | awk '$1 == "installed" { print $2 }')
            needed=$(apt_dependants "${pg[@]}")
            if [[ -n $needed ]]; then
                echo_info "PostgreSQL stays: ${needed//$'\n'/, } needs it. To remove all of them: apt-get purge ${pg[*]}"
                kept+=("$pkg")
                continue
            fi
            apt_remove --purge "${pg[@]}"
            ;;
        *) ;;
    esac
done
if ((${#kept[@]})); then
    swizdb set dispatcharr/packages "${kept[*]}"
else
    swizdb clear dispatcharr/packages
fi
rm_if_exists /install/.dispatcharr.lock

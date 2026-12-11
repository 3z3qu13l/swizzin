#!/bin/bash

if [ -f /install/.rutorrent.lock ]; then
    # ruTorrent reads it on every page load, and users added from now on no longer set it in their own config
    f=/srv/rutorrent/conf/config.php
    # shellcheck disable=SC2016 # PHP's variable, written as it is
    [[ -f $f && ! -L $f ]] && sed -i -E 's|^(\s*)//\s*(\$XMLRPCMountPoint\s*=\s*"/RPC2";)|\1\2|' "$f"

    cqbdir="/srv/rutorrent/plugins/theme/themes/club-QuickBox"
    #shellcheck source=sources/functions/rutorrent
    . /etc/swizzin/sources/functions/rutorrent
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    #shellcheck source=sources/functions/rtorrent
    . /etc/swizzin/sources/functions/rtorrent
    # also after a PHP version change, and before the theme update below: git then runs as root on it
    if rutorrent_setup_needed; then
        echo_progress_start "Running ruTorrent's PHP under its own account, its code root's, each profile its user's"
        rutorrent_setup
        echo_progress_done
    fi

    # Only a clone of its own: a copy without .git would make git act on /srv/rutorrent itself.
    # No credential prompt if the repository went private.
    if [[ -d $cqbdir/.git && $(git -C "$cqbdir" config --get remote.origin.url) == "$(rutorrent_cqb_url)" ]]; then
        if timeout 60 env GIT_TERMINAL_PROMPT=0 git -C "$cqbdir" fetch >> $log 2>&1 &&
            [[ ! $(git -C "$cqbdir" rev-parse HEAD) == $(git -C "$cqbdir" rev-parse @{u}) ]]; then
            echo_progress_start "Updating rutorrent theme"
            # not a pull: a shallow clone cannot merge once the fork's branch is rewritten
            git -C "$cqbdir" reset --hard @{u} >> $log 2>&1
            echo_progress_done
        fi
    elif [[ -d $cqbdir ]] && rm -rf "${cqbdir}.new" && rutorrent_cqb_clone "${cqbdir}.new"; then
        # QuickBox's own clone, or the copy kept by swizzin while GitHub was unavailable: switch to swizzin's fork
        echo_progress_start "Updating rutorrent theme from GitHub"
        rm -rf "${cqbdir}.old" && mv "$cqbdir" "${cqbdir}.old" && mv "${cqbdir}.new" "$cqbdir" && rm -rf "${cqbdir}.old"
        echo_progress_done
    else
        rm -rf "${cqbdir}.new"
    fi

    # rtx's share plugin pinned until 2026 failed with ruTorrent 5.3
    fmplugs=0
    if rutorrent_fm_share_needed; then
        echo_progress_start "Installing swizzin's corrected file manager share plugin"
        rutorrent_fm_share_install
        fmplugs=1
        echo_progress_done
    elif [[ -d /srv/rutorrent/plugins/filemanager-share ]] && _rutorrent_v5; then
        rutorrent_fm_share_link
    fi

    # the third party geoip2 plugin, archived in 2023 with a database frozen then, gives way to ruTorrent's own,
    # which reads DB-IP's monthly database. A server where geoip2 was removed with box rtx gets neither
    if [[ -d /srv/rutorrent/plugins/geoip2 ]]; then
        echo_progress_start "Replacing the geoip2 plugin with ruTorrent's geoip and DB-IP's database"
        if [[ -d /srv/rutorrent/plugins/geoip ]] || rutorrent_git checkout HEAD -- plugins/geoip >> "$log" 2>&1; then
            rm -rf /srv/rutorrent/plugins/geoip2
            rutorrent_plugin_confs
            if rutorrent_geoip_wanted; then rutorrent_geoip_setup; fi
            fmplugs=1
        else
            echo_warn "ruTorrent's geoip plugin could not be restored from its git data, geoip2 is kept until the next box update"
        fi
        echo_progress_done
    elif [[ -d /srv/rutorrent/plugins/geoip ]] && [[ ! -f /etc/systemd/system/swizzin-rutorrent-geoip.timer || ! -d /srv/rutorrent/plugins/geoip-dbip ]]; then
        # added with box rtx before swizzin downloaded a database for it, or geoip-dbip could not be installed
        rutorrent_plugin_confs
        if rutorrent_geoip_wanted; then
            rutorrent_geoip_setup
            fmplugs=1
        fi
    elif [[ -f /etc/systemd/system/swizzin-rutorrent-geoip.service ]] && ! cmp -s /etc/swizzin/scripts/rutorrent-geoip "$RUTORRENT_GEOIP_BIN"; then
        # the unit runs a copy of the script, out of the homes it hides: units that ran it from /etc/swizzin, or a newer script
        rutorrent_geoip_setup
    fi
    # the geoip plugin keeps the comments users write on peers in an SQLite file. The package of the PHP swizzin
    # runs: php-sqlite3 follows the distribution's default PHP, which a second PHP from another repository is not
    phpv=$(php_service_version)
    if [[ -d /srv/rutorrent/plugins/geoip ]] && ! check_installed "php${phpv}-sqlite3"; then
        echo_progress_start "Installing PHP's SQLite module for ruTorrent's peer comments"
        apt_install "php${phpv}-sqlite3"
        reload_php_fpm
        echo_progress_done
    fi
    # the opcache would keep serving the old files for minutes
    if [[ $fmplugs == 1 ]]; then /usr/local/bin/swizzin/php-fpm-cli -r 'opcache_reset();' >> "$log" 2>&1; fi
fi

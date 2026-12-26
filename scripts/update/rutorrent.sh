#!/bin/bash

if [ -f /install/.rutorrent.lock ]; then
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

    # why nginx refused a config of ruTorrent: it is tried again at each box update now
    rm -f /install/.rutorrent.nginx-php.failed /install/.rutorrent.nginx-media.failed

    # Only a clone of its own: a copy without .git would make git act on /srv/rutorrent itself.
    if [[ -d $cqbdir/.git && $(git -C "$cqbdir" config --get remote.origin.url) == "$(rutorrent_cqb_url)" ]]; then
        if git -C "$cqbdir" fetch >> "$log" 2>&1 &&
            [[ ! $(git -C "$cqbdir" rev-parse HEAD) == $(git -C "$cqbdir" rev-parse '@{u}') ]]; then
            echo_progress_start "Updating rutorrent theme"
            # not a pull: a shallow clone cannot merge once the fork's branch is rewritten
            git -C "$cqbdir" reset --hard '@{u}' >> "$log" 2>&1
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
    # installed before the patch. Only root's files: root never works in a folder another account could swap
    for plug in filemanager filemanager-media; do
        rutorrent_fm_escape_needed "$plug" && [[ $(stat -c %U /srv/rutorrent/plugins "/srv/rutorrent/plugins/$plug" | sort -u) == root ]] || continue
        echo_progress_start "Keeping scripts in file names out of ruTorrent's ${plug}"
        rutorrent_fm_escape "$plug" ||
            echo_warn "Could not patch ${plug} (see $log): a file name in a torrent can run a script in ruTorrent. Remove it, then install it again, with box rtx (this resets its conf.php)"
        fmplugs=1
        echo_progress_done
    done

    if [[ -d /srv/rutorrent/plugins/geoip ]] && [[ ! -f /etc/systemd/system/swizzin-rutorrent-geoip.timer || ! -d /srv/rutorrent/plugins/geoip-dbip ]]; then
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
    # the Referer also when a box upgrade nginx, or an nginx error of another app, took it away: API clients would get 403
    if rutorrent_nginx_referer_needed || rutorrent_nginx_login_needed; then
        echo_progress_start "Giving ruTorrent's PHP the Referer API clients need, and the user's name instead of their password"
        # refused by nginx: they warn, kept as it was, box update tries again. Written but not reloaded: the next reload
        # or start of nginx takes it
        written=
        rutorrent_nginx_referer && written=1
        rutorrent_nginx_login && written=1
        [[ -z $written ]] || systemctl reload nginx >> "$log" 2>&1 ||
            echo_warn "nginx did not reload (see $log): ruTorrent may refuse API clients, and gets the users' passwords, until systemctl reload nginx"
        echo_progress_done
    fi
    # written off before: a page on another site could make a logged-in browser drive its user's rTorrent. Only once
    # nginx gives the API clients, which send no Origin or Referer, one: they would get 403
    # shellcheck disable=SC2016 # matches the PHP variable as written
    if grep -q '^\s*\$enableCSRFCheck = false;' /srv/rutorrent/conf/config.php 2> /dev/null; then
        echo_progress_start "Turning on ruTorrent's check that requests come from its own page"
        if [[ -f /etc/nginx/apps/rutorrent.conf ]] && ! rutorrent_nginx_referer_needed && systemctl reload nginx >> "$log" 2>&1; then
            # shellcheck disable=SC2016 # matches the PHP variable as written
            sed -i 's/^\(\s*\)\$enableCSRFCheck = false;/\1$enableCSRFCheck = true;/' /srv/rutorrent/conf/config.php
            fmplugs=1
        else
            echo_warn "ruTorrent's check stays off, box update tries again"
        fi
        echo_progress_done
    fi
    # the opcache would keep serving the old files for minutes
    if [[ $fmplugs == 1 ]]; then /usr/local/bin/swizzin/php-fpm-cli -r 'opcache_reset();' >> "$log" 2>&1; fi
fi

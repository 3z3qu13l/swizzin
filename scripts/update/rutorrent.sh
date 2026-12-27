#!/bin/bash

# ruTorrent's disk indicator read the quota through it until 2026-12-27
rm -f /etc/sudoers.d/quota
rc=0
if [ -f /install/.rutorrent.lock ]; then
    cqbdir="/srv/rutorrent/plugins/theme/themes/club-QuickBox"
    #shellcheck source=sources/functions/rutorrent
    . /etc/swizzin/sources/functions/rutorrent
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    #shellcheck source=sources/functions/rtorrent
    . /etc/swizzin/sources/functions/rtorrent
    # swizzin's disk indicator read the quota through sudo, which the PHP of each user cannot use
    if [[ -f /install/.quota.lock ]] && grep -qs 'sudo /usr/bin/quota' /srv/rutorrent/plugins/diskspace/action.php; then rutorrent_fix_quota; fi
    # also after a PHP version change. What a step refuses is said, and tried again at the next box update
    if rutorrent_shared_account; then
        echo_progress_start "Running the ruTorrent of each user as that user"
        if rutorrent_user_config && rutorrent_setup; then
            echo_progress_done
        else
            rc=1
        fi
        if rutorrent_shared_account; then echo_warn "ruTorrent still has one account for all its users: fix what is said above, then run box update"; fi
    else
        rutorrent_user_config && rutorrent_setup || rc=1
    fi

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
    fi
    # the share plugin's link of before 2026-12-27, which nginx no longer reads
    if [[ -L /srv/fancyindex/share.php ]]; then rm -f /srv/fancyindex/share.php; fi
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
        rutorrent_php_restart
        echo_progress_done
    fi
    if [[ $fmplugs == 1 ]]; then rutorrent_php_restart; fi
fi
exit "$rc"

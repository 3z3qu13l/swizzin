#!/bin/bash
# nextcloud uninstaller
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# Nextcloud cannot go without its files and database, which a new install refuses to reuse: it stays unless the master
# agrees; NEXTCLOUD_PURGE=yes answers without a question
if ! ask_purge nextcloud "Removing Nextcloud deletes every Nextcloud user's files in /srv/nextcloud and its database. Continue?"; then
    echo_info "Nextcloud kept, its files and database included: back them up, then run box remove nextcloud again"
    exit 10
fi
# NEXTCLOUD_MYSQL_ROOT_PASSWORD set, even empty (root logs in through the socket), answers the password question. Without
# it or NEXTCLOUD_REMOVE_MARIADB=yes, the password must be typed: checked before any question
if [[ ! -v NEXTCLOUD_MYSQL_ROOT_PASSWORD && $NEXTCLOUD_REMOVE_MARIADB != yes ]] && ! { : < /dev/tty; } 2> /dev/null; then
    echo_error "No terminal to type the MariaDB root password: set NEXTCLOUD_MYSQL_ROOT_PASSWORD (empty when root logs in through the socket). Nextcloud was not removed"
    exit 1
fi
# NEXTCLOUD_REMOVE_MARIADB=yes or no answers without a question
remove_mariadb=''
if [[ $NEXTCLOUD_REMOVE_MARIADB == yes ]] || { [[ -z $NEXTCLOUD_REMOVE_MARIADB ]] && ask "Would you like to also remove the mysql/mariadb server?" N; }; then
    remove_mariadb=1
fi
# the server removed, root's socket login (which the install keeps) is tried
if [[ -v NEXTCLOUD_MYSQL_ROOT_PASSWORD || -n $remove_mariadb ]]; then
    password=$NEXTCLOUD_MYSQL_ROOT_PASSWORD
else
    echo_query "Please enter mysql root password so that nextcloud database and user can be dropped." "hidden"
    IFS= read -rs 'password' < /dev/tty
    echo
fi
remove_unit swizzin-nextcloud-cron.timer swizzin-nextcloud-cron swizzin-nextcloud-redis
rm -rf /srv/nextcloud
nginx_app_remove nextcloud /etc/nginx/apps/nextcloud.conf /root/nextcloud.nginx.conf
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
php_app_pool_remove nextcloud
# dropped even when the server goes: apt keeps /var/lib/mysql, where a later install would find them
echo_progress_start "Dropping nextcloud tables and user"
# the password goes in the environment, which only root can read, unlike the command line
if MYSQL_PWD=$password mysql --user=root >> "$log" 2>&1 <<< "DROP DATABASE IF EXISTS nextcloud; DROP USER IF EXISTS nextcloud@localhost, nextcloud@'127.0.0.1';"; then
    echo_progress_done "Nextcloud dropped from database"
else
    echo_warn "The nextcloud database and user could not be dropped (see $log): a later install stops on them until you drop them (DROP DATABASE nextcloud; DROP USER nextcloud@localhost;)"
fi
unset password
[[ -n $remove_mariadb ]] && apt_remove mariadb-server --purge
# Nextcloud is gone: a failed package removal below must not leave it marked installed
rm -f /install/.nextcloud.lock

# the install's packages; php-mysql is also Organizr's
packages=(php-gd php-redis)
[[ -f /install/.organizr.lock ]] || packages+=(php-mysql)
apt_remove "${packages[@]}"
#shellcheck source=sources/functions/redis
. /etc/swizzin/sources/functions/redis
redis_remove

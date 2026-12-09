#!/bin/bash
# nextcloud uninstaller
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

rm -rf /srv/nextcloud
rm -f /etc/nginx/apps/nextcloud.conf
nginx_reload

# NEXTCLOUD_REMOVE_MARIADB=yes or no answers without a question
if [[ $NEXTCLOUD_REMOVE_MARIADB == yes ]] || { [[ -z $NEXTCLOUD_REMOVE_MARIADB ]] && ask "Would you like to also remove the mysql/mariadb server?" N; }; then
    apt_remove mariadb-server --purge
else
    # set, even empty (root logs in through the socket), it answers the question
    if [[ -v NEXTCLOUD_MYSQL_ROOT_PASSWORD ]]; then
        password=$NEXTCLOUD_MYSQL_ROOT_PASSWORD
    else
        echo_query "Please enter mysql root password so that nextcloud database and user can be dropped." "hidden"
        read -s 'password'
        echo
    fi
    echo_progress_start "Dropping nextcloud tables and user"
    # the password goes in the environment, which only root can read, unlike the command line
    export MYSQL_PWD=$password
    host=$(mysql -u root --execute="select host from mysql.user where user = 'nextcloud';" | grep -E "localhost|127.0.0.1")
    mysql --user="root" --execute="DROP DATABASE nextcloud;"
    mysql --user="root" --execute="DROP USER nextcloud@$host;"
    unset MYSQL_PWD
    echo_progress_done "Nextcloud dropped from database"
fi
# Nextcloud is gone: a failed package removal below must not leave it marked installed
rm -f /install/.nextcloud.lock

# the install's packages; php-mysql is also Organizr's, libxml2-dev (no longer installed) also bazarr's and pyenv's
packages=(php-gd)
[[ -f /install/.organizr.lock ]] || packages+=(php-mysql)
[[ -f /install/.bazarr.lock || -d /opt/pyenv || -n $(apt_dependants libxml2-dev) ]] || packages+=(libxml2-dev)
apt_remove "${packages[@]}"

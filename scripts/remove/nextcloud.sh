#!/bin/bash
# nextcloud uninstaller
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

echo_query "Please enter mysql root password so that nextcloud database and user can be dropped." "hidden"
read -s 'password'
rm -rf /srv/nextcloud
rm /etc/nginx/apps/nextcloud.conf
nginx_reload

if ask "Would you like to also remove the mysql/mariadb server?" N; then
    apt_remove mariadb-server --purge
else
    echo_progress_start "Dropping nextcloud tables and user"
    # the password goes in the environment, which only root can read, unlike the command line
    export MYSQL_PWD=$password
    host=$(mysql -u root --execute="select host from mysql.user where user = 'nextcloud';" | grep -E "localhost|127.0.0.1")
    mysql --user="root" --execute="DROP DATABASE nextcloud;"
    mysql --user="root" --execute="DROP USER nextcloud@$host;"
    unset MYSQL_PWD
    echo_progress_done "Nextcloud dropped from database"
fi

rm /install/.nextcloud.lock

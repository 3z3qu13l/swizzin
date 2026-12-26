#!/bin/bash
# sources/functions/rutorrent: what a user's requests may open

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent

r=/srv/rutorrent
id rutorrent >/dev/null 2>&1 || useradd --system --user-group rutorrent
id -u rutorrent >/install/.rutorrent.account
mkdir -p "$r"/{plugins/data,php,lang,conf/users/user1,conf/users/user2,share/users} /home/user1/torrents/rtorrent
touch "$r"/{plugins/data/action.php,php/util.php,lang/en.php,rpc2.php,conf/config.php,conf/users/user1/config.php,conf/users/user2/config.php}
for name in user1 user2 user10; do
    mkdir -p "$r/share/users/$name/settings"
    touch "$r/share/users/$name/settings/loginmgr.dat"
done

# as ruTorrent's own
# shellcheck disable=SC2016 # PHP's variable
echo '<?php $rootPath = realpath(dirname(__FILE__) . "/..");' >"$r/php/util.php"

# opens <user> <path>: yes when PHP lets a request of <user> open <path>
_rutorrent_php_prepend >/opt/prepend.php
opens() {
    # shellcheck disable=SC2016 # PHP's variables
    php -d realpath_cache_size=0 -r '$_SERVER["REMOTE_USER"] = $argv[1]; require "/opt/prepend.php"; echo @file_exists($argv[2]) ? "yes" : "no";' "$1" "$2"
}
# shellcheck disable=SC2016 # PHP's variables
check "ruTorrent finds its own folder" "$r" "$(php -r '$_SERVER["REMOTE_USER"] = "user1"; require "/opt/prepend.php"; echo $rootPath;')"
for path in plugins/data/action.php php/util.php lang/en.php rpc2.php conf/config.php conf/users/user1/config.php share/users/user1 share/users/user1/settings/loginmgr.dat; do
    check "a user's request opens $path" yes "$(opens user1 "$r/$path")"
done
for path in share/users share/users/user2/settings/loginmgr.dat share/users/user10/settings/loginmgr.dat conf/users/user2/config.php; do
    check "not $path" no "$(opens user1 "$r/$path")"
done
ln -s "$r/share/users/user2/settings/loginmgr.dat" /home/user1/torrents/rtorrent/link
check "nor through a link in their downloads" no "$(opens user1 /home/user1/torrents/rtorrent/link)"
check "a request without a user opens no profile" no "$(opens "" "$r/share/users/user1/settings/loginmgr.dat")"

exit "$fails"

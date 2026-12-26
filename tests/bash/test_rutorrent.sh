#!/bin/bash
# sources/functions/rutorrent: what a user's requests may open, and the users' profiles box remove keeps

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
# PHP reads the list of folders as separated by ":", and the user chooses this name
rm -rf /home/user1/torrents/rtorrent
mkdir "/home/user1/x:"
ln -s "/home/user1/x:" /home/user1/torrents/rtorrent
chown -Rh user1: /home/user1
check "nor with a ':' in the name of their downloads folder" no "$(opens user1 "$r/share/users/user2/settings/loginmgr.dat")"
rm -f /home/user1/torrents/rtorrent
mkdir -p /srv/log
touch /srv/log/errors.log
# shellcheck disable=SC2016 # PHP's variables
check "each user has a log of their own" "/srv/log/errors-user1.log no yes" "$(php -r '
    $_SERVER["REMOTE_USER"] = "user1"; $log_file = "/srv/log/errors.log"; require "/opt/prepend.php";
    echo $log_file, " ", @file_exists("/srv/log/errors.log") ? "yes" : "no", " ", @file_put_contents($log_file, "x") ? "yes" : "no";')"
check "a request without a user opens no profile" no "$(opens "" "$r/share/users/user1/settings/loginmgr.dat")"

# box remove keeps the profiles while a process of the user is still in theirs. It swaps a folder for a link just before
# root's first chown runs, once find has listed the files
rm -rf "$r/share/users"
mkdir -p "$r"/share/users/user1/settings /srv/system /opt/bin
echo "root's" >/srv/system/file
echo "rutorrent's" >"$r/share/users/user1/settings/file"
chown -R user1:user1 "$r/share/users/user1"
chown rutorrent: "$r/share/users/user1/settings/file"
mkfifo -m 666 /opt/swap /opt/swapped
# shellcheck disable=SC2016 # the user's sh expands it
timeout 30 runuser -u user1 -- sh -c 'cd /srv/rutorrent/share/users/user1 && echo in >/opt/swapped && read -r _ </opt/swap && mv settings moved && ln -s /srv/system settings; echo done >/opt/swapped' &
read -r _ </opt/swapped
cat >/opt/bin/chown <<'CHOWN'
#!/bin/bash
if [[ $* == *user1:user1* ]] && mkdir /opt/once 2>/dev/null; then
    echo go >/opt/swap
    read -r _ </opt/swapped
fi
exec /usr/bin/chown "$@"
CHOWN
chmod 755 /opt/bin/chown
# shellcheck disable=SC2034 # read by the function: on the disk of /srv, as on a server, where mv keeps the folders
rutorrent_kept=/srv/kept
# shellcheck disable=SC2329 # check_rc calls it
keep() { (
    export PATH=/opt/bin:$PATH RUTORRENT_PURGE=no
    rutorrent_keep_profiles
); }
check_rc "the profiles are kept" 0 keep
wait
check "the swap took place" "/srv/system" "$(readlink /srv/kept/user1/settings)"
check "a file of the system behind it stays root's" root "$(stat -c %U /srv/system/file)"
check "the file ruTorrent wrote is the user's" user1 "$(stat -c %U /srv/kept/user1/moved/file)"

exit "$fails"

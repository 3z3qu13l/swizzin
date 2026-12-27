#!/bin/bash
# sources/functions/rutorrent: each user's folders and share links are theirs, their former common account goes, and the
# users' profiles box remove keeps
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
# shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent

r=/srv/rutorrent
systemctl() { :; }
restart_php_fpm() { :; }
_get_user_list() { printf '%s\n' master1 user1; }
mkdir -p "$r"/{plugins,conf/users,share}

check_rc "the users' confs" 0 rutorrent_user_config
check "no conf is written twice" "" "$(
    before=$(stat -c %y "$r"/conf/users/*/*)
    rutorrent_user_config
    diff <(echo "$before") <(stat -c %y "$r"/conf/users/*/*)
)"
for name in master1 user1; do _rutorrent_user_dirs "$name"; done
# opens <user> <path>: yes when the user reads or writes it
opens() { if _test_as "$1" -r "$2" || _test_as "$1" -w "$2"; then echo yes; else echo no; fi; }
for path in share/users conf/users; do
    check "a user opens their $path" yes "$(opens user1 "$r/$path/user1")"
    check "not another's" no "$(opens user1 "$r/$path/master1")"
done
check "nor another's log" "yes no" "$(opens user1 /var/log/rutorrent/errors-user1.log) $(opens user1 /var/log/rutorrent/errors-master1.log)"
check "they only read their conf" no "$(_test_as user1 -w "$r/conf/users/user1/config.php" && echo yes || echo no)"
check "and cannot put a link in place of their profile" no "$(_test_as user1 -w "$r/share/users" && echo yes || echo no)"

# the address of the share links names the user for nginx only
id=$(cat "$r/conf/users/user1/share.id")
check "a user's share links have an id of 16 characters" 16 "${#id}"
check "which nginx maps to them" "  $id user1;" "$(_rutorrent_maps | grep user1)"
check "another user has another" no "$([[ $id == "$(cat "$r/conf/users/master1/share.id")" ]] && echo yes || echo no)"
rm -rf "$r/conf/users"
rutorrent_user_config
check "the same after a new install" "$id" "$(cat "$r/conf/users/user1/share.id")"

check "no user's name gives another user's socket" "/run/swizzin-rutorrent/%i.sock /run/swizzin-rutorrent/%i.share.sock" "$(_rutorrent_php_socket | sed -n 's/^ListenStream=//p' | paste -sd ' ')"
check_rc "a name cannot have the dot that makes the second one" 1 grep -qE "$swizzin_user_regex" <<<"user1.share"

# box update writes ruTorrent's nginx conf again: the admin's access rules stay
rutorrent_nginx_conf=/etc/nginx/apps/rutorrent.conf
_rutorrent_nginx_conf | sed -e '/fastcgi_max_temp_file_size/d' -e '/^  auth_basic "/i\  satisfy all;\n  allow 192.0.2.1;\n  deny all;' \
    -e 's|^  auth_basic_user_file .*|  auth_basic_user_file /etc/htpasswd.d/htpasswd.master1;|' >"$rutorrent_nginx_conf"
nginx_config_ok() { true; }
_rutorrent_nginx_write >/dev/null
check "the access rules of the admin stay" "satisfy all; allow 192.0.2.1; deny all; auth_basic_user_file /etc/htpasswd.d/htpasswd.master1;" \
    "$(grep -E '^  (satisfy|allow|deny|auth_basic_user_file) ' "$rutorrent_nginx_conf" | sed 's/^ *//' | sort -s -k1,1r | sort -s -t' ' -k1,1 | awk '{l[$1] = $0} END {print l["satisfy"], l["allow"], l["deny"], l["auth_basic_user_file"]}')"
check "with the new line, and no copy to compare" "1 no" "$(grep -c max_temp "$rutorrent_nginx_conf") $([[ -e $rutorrent_nginx_conf.bak ]] && echo yes || echo no)"
before=$(cat "$rutorrent_nginx_conf")
check_rc "nothing to do the next time" 1 rutorrent_nginx_needed
_rutorrent_nginx_write >/dev/null
check "the same conf again" "$before" "$(cat "$rutorrent_nginx_conf")"

# what the former account owned in the profiles goes to their users while a process of theirs is still there. It swaps a
# folder for a link just before root's first chown runs, once find has listed the files
id rutorrent >/dev/null 2>&1 || useradd --system --user-group rutorrent
id -u rutorrent >/install/.rutorrent.account
rm -rf "$r/share/users"
mkdir -p "$r"/share/users/user1/settings /srv/system /opt/bin
echo "root's" >/srv/system/file
echo "rutorrent's" >"$r/share/users/user1/settings/file"
chown -R user1:user1 "$r/share/users/user1"
chown rutorrent: "$r/share/users/user1/settings/file"
touch "$r/share/users/user1/other"
chown user2: "$r/share/users/user1/other"
mkdir -p /home/user1/.sessions /home/user1/torrents/rtorrent
touch /home/user1/torrents/rtorrent/file
chown -R user1: /home/user1/.sessions /home/user1/torrents
setfacl -m u:rutorrent:rx /home/user1
setfacl -m u:rutorrent:rx,d:u:rutorrent:r /home/user1/.sessions
setfacl -R -m u:rutorrent:rX /home/user1/torrents
# nginx still sends its requests to the former account
touch "$r/conf/config.php"
# shellcheck disable=SC2329 # check_rc calls it
no_reload() { (
    rutorrent_php() { :; }
    rutorrent_nginx_update() { :; }
    nginx_reload() { false; }
    rutorrent_setup
); }
check_rc "nothing goes while nginx does not reload" 1 no_reload
check "the former account is still there" rutorrent "$(id -un rutorrent)"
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
# shellcheck disable=SC2329 # check_rc calls it
drop() { (
    export PATH=/opt/bin:$PATH
    rutorrent_shared_drop
); }
check_rc "the former account is taken away" 0 drop
wait
check "the swap took place" "/srv/system" "$(readlink "$r/share/users/user1/settings")"
check "a file of the system behind it stays root's" root "$(stat -c %U /srv/system/file)"
check "the file ruTorrent wrote is the user's" user1 "$(stat -c %U "$r/share/users/user1/moved/file")"
check "not one of another user" user2 "$(stat -c %U "$r/share/users/user1/other")"
check "the account is gone" "" "$(getent passwd rutorrent)"
check "with its access to the home, the session and the downloads" "" "$(getfacl -cpRn /home/user1 | grep -E '^(default:)?user:[0-9]')"
check_rc "nothing is left to do" 1 rutorrent_shared_account

# shellcheck disable=SC2034 # read by the function: on the disk of /srv, as on a server, where mv keeps the folders
rutorrent_kept=/srv/kept
# shellcheck disable=SC2034 # read by the function
RUTORRENT_PURGE=no
check_rc "box remove keeps the profiles" 0 rutorrent_keep_profiles
check "for root only" "700 root" "$(stat -c '%a %U' /srv/kept)"
check "with their files" "rutorrent's" "$(cat /srv/kept/user1/moved/file)"

exit "$fails"

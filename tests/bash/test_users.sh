#!/bin/bash
# sources/functions/users: names, passwords, and what root reads and writes in a user's home
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

check "the users, the master included" "master1 user1 user2" "$(_get_user_list | paste -sd ' ')"
echo "x:y" >/root/.swizzin/users/stray.info
echo "user1:other" >"/root/.swizzin/users/bad name.info"
ln -s /root/.master.info /root/.swizzin/users/link.info
check "a stray file, a bad name or a link is no user" "master1 user1 user2" "$(_get_user_list | paste -sd ' ')"
rm /root/.swizzin/users/{stray,"bad name",link}.info
info=/root/.swizzin/users/user1.info
chmod 644 "$info"
check_rc "a password file is written again" 0 _write_info user1 "New:one" "$info"
check "for root only" "600 New:one" "$(stat -c %a "$info") $(_get_user_password user1)"
sync() { return 1; }
check_rc "a full disk" 1 _write_info user1 lost "$info"
unset -f sync
check "leaves the last one, and nothing beside it" "New:one 1" "$(_get_user_password user1) $(find /root/.swizzin/users -name 'user1*' | wc -l)"
_write_info user1 "Pw one" "$info"
check "a password with a colon" "Pw:two" "$(_get_user_password user2)"
check_rc "no password for another account" 1 _get_user_password www-data

for port in 1 8080 65535; do check_rc "port $port" 0 _valid_port "$port"; done
# shellcheck disable=SC2016 # a command hidden in a value, as text
for port in "" 0 65536 99999 -1 80a "80 81" 'x[$(id)]'; do check_rc "not a port: '$port'" 1 _valid_port "$port"; done

# username_check, without a terminal: it ends the script on a refused name
_no_terminal() { return 0; }
groupadd somegroup 2>/dev/null
mkdir -p /run/swizzin-test-run
for name in good good-name _x a1; do
    # shellcheck disable=SC2030,SC2034 # read by username_check
    check_rc "user name $name" 0 eval "(user=$name; username_check)"
done
for name in root www-data Upper 1first "two words" 'a$' ../x x/y somegroup nginx sonarr aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa swizzin-test-run; do
    # shellcheck disable=SC2030,SC2031,SC2034 # read by username_check
    check_rc "refused user name $name" 1 eval "(user='$name'; username_check)"
done
rmdir /run/swizzin-test-run

home=/home/user1
_as_user user1 mkdir -p "$home/.config/app"
printf '[database]\nport = 5432\n[server]\nport = 8123 # web\n' | _as_user user1 tee "$home/.config/app/config.toml" >/dev/null
check "the port, not the database's" 8123 "$(_user_conf_port user1 "$home/.config/app/config.toml" port)"
# shellcheck disable=SC2016 # as text
echo 'port = $(touch /root/owned)' | _as_user user1 tee "$home/.config/app/config.toml" >/dev/null
check_rc "a port that is no number" 1 _user_conf_port user1 "$home/.config/app/config.toml" port

echo "root's" >/root/secret
chmod 644 /root/secret
echo "old" | _as_user user1 tee "$home/conf" >/dev/null
_as_user user1 chmod 600 "$home/conf"
_rewrite_file user1 "$home/conf" sed 's/old/new/'
check "a user's file is rewritten" "new 600 user1" "$(cat "$home/conf") $(stat -c '%a %U' "$home/conf")"
_rewrite_file user1 "$home/conf" sed d
check "a filter that prints nothing changes nothing" "new" "$(cat "$home/conf")"
_as_user user1 ln -sf /root/secret "$home/conf"
_rewrite_file user1 "$home/conf" sed "s/root's/taken/"
echo "taken" | _write_user_file user1 "$home/conf"
check "a planted link to root's file is not followed" "root's root" "$(cat /root/secret) $(stat -c %U /root/secret)"
chmod 600 /root/secret
chmod 755 /root
rm_as_user user1 "$home/conf"
_as_user user1 ln -s /root/secret "$home/conf"
_rewrite_file user1 "$home/conf" cat
check "nor read for the user" "" "$(_as_user user1 cat "$home/conf" 2>/dev/null)"
_as_user user1 ln -s /root "$home/planted"
echo "x" | _write_user_file user1 "$home/planted/new" 2>/dev/null
check "a planted link to root's folder is not followed" "" "$(ls /root/new 2>/dev/null)"
rm_as_user user1 "$home/planted/secret" >/dev/null
check "nor to delete" "root's" "$(cat /root/secret)"
chmod 700 /root

exit "$fails"

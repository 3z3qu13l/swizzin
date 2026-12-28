#!/bin/bash
# sources/functions/rutorrent: each user's folders and share links are theirs, and so are the profiles box remove
# kept for them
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
# who could enter the profile when its folders were made, and what was given to the user last
made=$(mktemp)
bin=$(mktemp -d)
printf '#!/bin/sh\necho "$@" >>%s\nexec %s "$@"\n' "$bin/log" "$(command -v chown)" >"$bin/chown"
chmod 755 "$bin/chown"
install() {
    command install "$@" || return
    [[ $* != *share/users/user1* ]] || stat -c '%U %a' "$r/share/users/user1" >>"$made"
}
for name in master1 user1; do PATH=$bin:$PATH _rutorrent_user_dirs "$name"; done
unset -f install
check "a profile is root's until it is whole" "root 700" "$(cat "$made")"
check "then given to the user, its top folder last" "-h user1:user1 ./user1" "$(grep '^-h user1:' "$bin/log" | tail -n 1)"
rm -rf "$made" "$bin"
check "all of it, closed" "user1 700,user1 700,user1 700,user1 700" "$(stat -c '%U %a' "$r"/share/users/user1{,/settings,/torrents,/tmp} | paste -sd ,)"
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

# a profile box remove kept, of an earlier account of that name, whose number another one has now
rm -rf "$r/share/users/user1"
mkdir -p "$r/share/users/user1/settings" /srv/system
echo "root's" >/srv/system/file
echo "kept" >"$r/share/users/user1/settings/file"
ln -s /srv/system/file "$r/share/users/user1/link"
ln /srv/system/file "$r/share/users/user1/hard"
chown -Rh user2: "$r/share/users/user1/settings" "$r/share/users/user1/link"
chown user2: "$r/share/users/user1"
check_rc "it goes to the new account" 0 _rutorrent_user_dirs user1
check "with its files" "user1 user1" "$(stat -c %U "$r/share/users/user1" "$r/share/users/user1/settings/file" | paste -sd ' ')"
check "not a file of the system behind a link, soft or hard" root "$(stat -c %U /srv/system/file)"

# shellcheck disable=SC2034 # read by the function: on the disk of /srv, as on a server, where mv keeps the folders
rutorrent_kept=/srv/kept
# shellcheck disable=SC2034 # read by the function
RUTORRENT_PURGE=no
check_rc "box remove keeps the profiles" 0 rutorrent_keep_profiles
check "for root only" "700 root" "$(stat -c '%a %U' /srv/kept)"
check "with their files" kept "$(cat /srv/kept/user1/settings/file)"

# back at the next install, on the disk of /srv then on another one (/root is a mount of its own here), where mv copies.
# owner <path>: who has it, and none when it is not there
owner() { stat -c %U "$1" 2>/dev/null || echo none; }
# rutorrent_install, without its downloads
install_again() (
    for f in apt_install rutorrent_plugin_confs rutorrent_fm_clone rutorrent_fm_config rutorrent_ratiocolor_install \
        rutorrent_club_quickbox git; do eval "$f() { :; }"; done
    rutorrent_geoip_wanted() { false; }
    rutorrent_install
)
for kept in /srv/kept /root/kept; do
    [[ $kept == "$rutorrent_kept" ]] || mv "$rutorrent_kept" "$kept"
    rutorrent_kept=$kept
    echo "== kept in $kept"
    # the number of user1's former account is user2's now, and gone's account was deleted
    mkdir -p "$kept/gone"
    ln -sfn /srv/system/file "$kept/gone/link"
    chown -Rh user2: "$kept/user1/settings" "$kept/gone"
    chown user2: "$kept/user1"
    # an install that stopped after it made empty ones
    rm -rf "$r/share/users"
    _rutorrent_user_dirs user1

    # box remove nginx, then
    check_rc "a removal before they are back" 0 rutorrent_keep_profiles
    check "leaves them" kept "$(cat "$kept/user1/settings/file")"

    mv() { return 1; }
    check_rc "an install that cannot put them back fails" 1 _rutorrent_take_back
    unset -f mv
    check "and leaves them" kept "$(cat "$kept/user1/settings/file")"

    # its clone is already there
    check_rc "the next one puts them back" 0 install_again
    check "in place of the empty ones" "kept none none" "$(cat "$r/share/users/user1/settings/file") $(owner "$kept") $(owner "$kept.old")"
    check "root's, whoever has the number of their user" "root root root root" \
        "$(owner "$r/share/users/user1") $(owner "$r/share/users/user1/settings/file") $(owner "$r/share/users/gone") $(owner "$r/share/users/gone/link")"
    check "not a file of the system behind a link" root "$(owner /srv/system/file)"
    _rutorrent_user_dirs user1
    check "then the user's" "user1 user1" "$(owner "$r/share/users/user1") $(owner "$r/share/users/user1/settings/file")"

    check_rc "box remove keeps them again" 0 rutorrent_keep_profiles
    check "whole" "kept none" "$(cat "$kept/user1/settings/file") $(owner "$r/share/users")"
done

# stopped between the two renames, on another disk: both are whole, and the next one starts again
mkdir -p "$r/share/users"
mv() { [[ $* != *"$rutorrent_kept.old" ]] && command mv "$@"; }
check_rc "a move stopped before its end" 1 _rutorrent_take_back
unset -f mv
check "both whole" "kept kept" "$(cat "$rutorrent_kept/user1/settings/file") $(cat "$r/share/users/user1/settings/file")"
check_rc "done by the next one" 0 _rutorrent_take_back
check "whole" "kept none" "$(cat "$r/share/users/user1/settings/file") $(owner "$rutorrent_kept")"

# to another disk, cp goes by path: it starts once the users can no longer change the tree
cp() {
    owner "$r/share/users/user1/settings"
    stat -c %a "$r" "$r/share/users/user1"
    command cp "$@"
} >>/srv/cp.log
_rutorrent_user_dirs user1
check_rc "box remove to another disk" 0 rutorrent_keep_profiles
unset -f cp
check "copies what is root's, and closed" "root 700 700" "$(paste -sd ' ' /srv/cp.log)"

# an install that did not take them back, and users who went on with new ones: a removal deletes neither
_rutorrent_user_dirs user1
echo "new" >"$r/share/users/user1/settings/file"
touch /install/.rutorrent.lock
check_rc "box remove with a copy never used again" 0 rutorrent_keep_profiles
check "keeps the last ones" new "$(cat "$rutorrent_kept/user1/settings/file")"
check "and the former ones" kept "$(cat "$rutorrent_kept".*/user1/settings/file)"

# box deluser, once ruTorrent is removed
rm -f /install/.rutorrent.lock "$rutorrent_nginx_conf"
mkdir -p "$rutorrent_kept/user2"
rutorrent_user_remove user1 >/dev/null 2>&1
check "a deleted user's profile goes, in every copy" 0 "$(find "$rutorrent_kept"* -mindepth 1 -maxdepth 1 -name user1 | wc -l)"
check "not another's" root "$(owner "$rutorrent_kept/user2")"

rm -rf "$rutorrent_kept"*
mkdir -p "$r/share/users"
check_rc "box remove when nobody has a profile yet" 0 rutorrent_keep_profiles

# shellcheck disable=SC2034 # read by the function
RUTORRENT_PURGE=yes
mkdir -p "$r/share/users"
check_rc "box remove, when asked, deletes them" 0 rutorrent_keep_profiles
check "every copy" "" "$(compgen -G "$rutorrent_kept*")"

exit "$fails"

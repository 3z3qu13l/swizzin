#!/bin/bash
# sources/functions/users: the web logins and the sudo rules, which a bad edit would close to everyone; the fstab line of
# sources/functions/quota, which would stop the boot
# shellcheck disable=SC2016,SC2329 # a hash's prefix, as text; the command it stands in for is called by the function tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/quota
. /etc/swizzin/sources/functions/quota

f=/etc/htpasswd
rm -f "$f"
_htpasswd_set "$f" user1 <<<one
check "a new file is root's only" "600 root" "$(stat -c '%a %U' "$f")"
_htpasswd_set "$f" user2 <<<two
_htpasswd_set "$f" user10 <<<ten
_htpasswd_perms "$f"
rights=$(getfacl -cpE "$f")
check "nginx reads it, the others do not" "user:www-data:r-- other::---" "$(grep -E 'www-data|other' <<<"$rights" | paste -sd ' ')"
others=$(grep -v '^user1:' "$f")
_htpasswd_set "$f" user1 <<<'new:pa$$'
check "the others' lines do not change" "$others" "$(grep -v '^user1:' "$f")"
hash=$(sed -n 's/^user1://p' "$f")
check "the user has one line, with the new password" "$hash" "$(openssl passwd -6 -salt "$(cut -d'$' -f3 <<<"$hash")" -stdin <<<'new:pa$$')"
check "the file keeps its rights" "$rights" "$(getfacl -cpE "$f")"
_htpasswd_line "$f" user1
check "a user taken out" "user2 user10" "$(cut -d: -f1 "$f" | paste -sd ' ')"
before=$(<"$f")
openssl() { return 1; }
check_rc "a password that could not be hashed" 1 _htpasswd_set "$f" user2 <<<x
unset -f openssl
check "leaves the file as it is" "$before" "$(<"$f")"
check "no draft left behind" "" "$(find /etc -maxdepth 1 -name '.htpasswd.*')"

# with the visudo of this release: sudo's, or sudo-rs's
rules=/etc/sudoers.d
mkdir -p "$rules"
rule1='user1 ALL = (root) NOPASSWD: /usr/bin/true'
rule2='user2 ALL = (root) NOPASSWD: /usr/bin/true'
check_rc "a sudo rule" 0 _install_sudoers test "$rule1"
check "root only reads it" "440 root" "$(stat -c '%a %U' "$rules/test")"
check_rc "one visudo refuses" 1 _install_sudoers test 'user1 ALL = (root'
check "leaves the former one" "$rule1" "$(cat "$rules/test")"
check_rc "unless its other form is accepted" 0 _install_sudoers test 'user1 ALL = (root' "$rule2"
check "which is installed" "$rule2" "$(cat "$rules/test")"
check "no draft of a rule left behind" "" "$(find "$rules" -name '.swizzin.*')"
for name in user1 good-name; do
    check_rc "the rule of $name is valid" 0 _write_user_sudoers "$name"
    rm -f "$rules/$(_user_sudoers "$name")"
done
rm -f "$rules/test"

systemctl() { :; }
fstab='UUID=a / ext4 defaults,usrjquota=aquota.user,jqfmt=vfsv1 0 1
UUID=b /home ext4 noatime,errors=remount-ro,usrjquota=aquota.user,jqfmt=vfsv1 0 2'
echo "$fstab" >/etc/fstab
quota_fstab_strip 2
check "the quota options leave one line" "$(sed '2s/,usrjquota=aquota.user,jqfmt=vfsv1//' <<<"$fstab")" "$(cat /etc/fstab)"
# shellcheck disable=SC2119 # its argument is optional
quota_fstab_strip
check "or all of them" "defaults noatime,errors=remount-ro" "$(awk '{print $4}' /etc/fstab | paste -sd ' ')"

exit "$fails"

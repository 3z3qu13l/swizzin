#!/bin/bash
# sources/functions/peruser: the install of an app each user has an instance of
# shellcheck disable=SC2034,SC2329 # what the functions tested read, and the commands they call

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

steps=/root/steps
local_guard_update() { echo "rules" >>"$steps"; }
systemctl() { [[ $1 != enable ]] || echo "start ${*: -1}" >>"$steps"; }
nginx_app_setup() { :; }
peruser_answers() { :; }
unit_peruser_write() { :; }
test_peruser_download_latest() { :; }
test_peruser_account() { cat >/dev/null; }
_app_has_account() { :; }
_peruser_conf() { echo "port = $port"; }
peruser_ports=(10001 32001 port)
# box install, of an app named as this script: port_again reads the name there
run() { (peruser_install test_peruser master1 user1 user2) >/dev/null 2>&1; }
ports() { cat /home/{master1,user1,user2}/.config/test_peruser/config.toml | sort -u | wc -l; }

run
check "one pass of the rules for all the users, before the first start" \
    "rules start test_peruser@master1 start test_peruser@user1 start test_peruser@user2" "$(paste -sd ' ' "$steps")"
check "a port each" 3 "$(ports)"

# kept settings that name the same port: the rules would leave it to neither
rm -f /install/.test_peruser.lock
for name in user1 user2; do
    echo "port = 12345" | _as_user "$name" tee "/home/$name/.config/test_peruser/config.toml" >/dev/null
done
run
check "two users who kept the same port do not share it" "3 port = 12345" "$(ports) $(cat /home/user1/.config/test_peruser/config.toml)"

rm -f "$steps"
user_app_answers() { :; }
(peruser_adduser test_peruser user1) >/dev/null 2>&1
check "box adduser: the rules, then the start" "rules start test_peruser@user1" "$(paste -sd ' ' "$steps")"

rm -f "$steps" /install/.test_peruser.lock
mv /root/.swizzin/users/user2.info /root/user2.info
run
check "a user who cannot be set up is left out" "rules start test_peruser@master1 start test_peruser@user1" "$(paste -sd ' ' "$steps")"
mv /root/user2.info /root/.swizzin/users/user2.info

rm -f "$steps" /install/.test_peruser.lock
mv /root/.master.info /root/master.info
echo "master1:" >/root/.master.info
run
check "without the master's, nothing starts" "" "$(cat "$steps" 2>/dev/null)"
check "nor is the app installed" no "$([[ -f /install/.test_peruser.lock ]] && echo yes || echo no)"
mv /root/master.info /root/.master.info

exit "$fails"

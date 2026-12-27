#!/bin/bash
# sources/functions/transmission: a user's settings.json, read and written under both names of its keys
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission

systemctl() { :; }
conf=/home/user1/.config/transmission-daemon/settings.json
_as_user user1 mkdir -p "${conf%/*}"
# settings <json>: writes the user's settings.json
settings() { echo "$1" | _as_user user1 tee "$conf" >/dev/null; }

settings '{"rpc-port": 9118, "rpc-authentication-required": false}'
check "a value" 9118 "$(transmission_setting user1 rpc-port)"
check "false is a value" false "$(transmission_setting user1 rpc-authentication-required)"
check "no value" "" "$(transmission_setting user1 rpc-password)"
settings '{"rpc_port": 9119}'
check "the name Transmission 5 gives" 9119 "$(transmission_setting user1 rpc-port)"
settings '{"rpc_port": 9119, "rpc-port": 9118}'
check_rc "two names that differ give no port" 1 _valid_port "$(transmission_setting user1 rpc-port)"

password='a"b\\c&/é'
for key in rpc-password rpc_password; do
    settings "{\"$key\": \"{hash\", \"rpc-port\": 9118}"
    transmission_chpasswd user1 "$password"
    check "a new password in $key, under that name only" "{\"$key\":$(printf %s "$password" | jq -Rs .),\"rpc-port\":9118}" "$(jq -c . "$conf")"
done
settings 'not json'
check "a file it cannot change says so" yes "$(transmission_chpasswd user1 "$password" 2>&1 | grep -q 'Could not change' && echo yes)"
check "and stays" "not json" "$(cat "$conf")"

# box remove nginx: open to every address only when the admin asks for it
# shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
_get_user_list() { echo user1; }
behind() { settings "{\"rpc-port\": 9118, \"rpc-bind-address\": \"127.0.0.1\", \"rpc-password\": \"$1\", \"rpc-authentication-required\": true}"; }
address() { transmission_setting user1 rpc-bind-address; }
behind x
transmission_off_nginx >/root/out 2>&1
check "without nginx it stays on 127.0.0.1" "127.0.0.1 yes" "$(address) $(grep -q 'ssh -L 9118' /root/out && echo yes)"
TRANSMISSION_REMOTE=yes transmission_off_nginx >/dev/null 2>&1
check "unless the admin asks" 0.0.0.0 "$(address)"
behind ""
TRANSMISSION_REMOTE=yes transmission_off_nginx >/dev/null 2>&1
check "never without a login" 127.0.0.1 "$(address)"

exit "$fails"

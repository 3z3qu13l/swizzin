#!/bin/bash
# sources/functions/localguard: which local port gets a rule, and for whom
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

uid1=$(id -u user1)
uid2=$(id -u user2)
masteruid=$(id -u master1)
# port -> "<uid of its listener> <pid>", what the stub of ss answers
declare -A listeners=()
ss() {
    local port=${*: -1}
    port=${port##*:}
    [[ -n ${listeners[$port]} ]] || return 0
    echo "LISTEN 0 128 127.0.0.1:$port 0.0.0.0:* users:((\"app\",pid=${listeners[$port]#* },fd=3)) uid:${listeners[$port]% *} ino:1 sk:1"
}
declare -A unit_user=()
systemctl() { echo "${unit_user[${*: -1}]}"; }

# kept <entry>...: the ports _local_guard_checked keeps, each with its owner
kept() { printf '%s\n' "$@" | _local_guard_checked 2>/dev/null | awk '{print $1 ":" $2}' | paste -sd ' '; }

check "a user's own port" "10500:user1" "$(kept "10500 user1 autobrr guard user")"
check "below 1024" "" "$(kept "443 user1 autobrr guard user")"
check "an app of the server has it" "9000:master1" "$(kept "9000 master1 seerr guard system" "9000 user1 autobrr guard user")"

echo "proxy_pass http://127.0.0.1:8989;" >/etc/nginx/apps/sonarr.conf
check "an nginx conf hands requests to it" "" "$(kept "8989 user1 autobrr guard user")"

echo "server 127.0.0.1:10600;" >/etc/nginx/conf.d/swizzin-user2.autobrr.conf
check "another user's upstream" "" "$(kept "10600 user1 autobrr guard user")"
check "two claim it, the upstream says whose" "10600:user2" "$(kept "10600 user1 autobrr guard user" "10600 user2 autobrr guard user")"

swizdb set ports/10700 flood
check "port gave it to another app" "" "$(kept "10700 user1 autobrr guard user")"
swizdb set ports/10800 autobrr
listeners[10800]="$uid2 1"
check "a squatter listens on a registered port" "10800:user1" "$(kept "10800 user1 autobrr guard user")"
listeners[10900]="$uid2 1"
check "another account listens on one nobody registered" "" "$(kept "10900 user1 autobrr guard user")"
check "two claim it: the one who listens" "10900:user2" "$(kept "10900 user1 autobrr guard user" "10900 user2 autobrr guard user")"
check "two claim it, nobody listens" "" "$(kept "11000 user1 autobrr guard user" "11000 user2 autobrr guard user")"
check "no second rule on a guarded port" "9000:master1" "$(kept "9000 master1 seerr guard system" "9000 $masteruid seerr answer system")"
check "a user who is gone" "" "$(kept "10500 nobody9 autobrr guard user")"

unit_user[sonarr]=master1
check "the account of the app's unit" "$masteruid" "$(_local_guard_service_uid 8989 sonarr)"
# a process of no service: the test itself runs in one on GitHub
listeners[8989]="$uid1 999999999"
check "the unit's, whoever took the port" "$masteruid" "$(_local_guard_service_uid 8989 sonarr)"
unit_user[a]=user1 unit_user[b]=user2
check "units of two accounts tell nothing" "" "$(_local_guard_service_uid 8990 a b)"

exit "$fails"

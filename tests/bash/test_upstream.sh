#!/bin/bash
# sources/functions/nginx: nginx connects to the port of a user's app only when that port is theirs
# shellcheck disable=SC2329 # the command it stands in for is called by the function tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

# port -> "[<address> ]<uid:N>" of its listeners (root: no uid shown), one per line, what the stub of ss answers
declare -A listeners=()
ss() {
    local port=${*: -1} l
    port=${port##*:}
    [[ -v listeners[$port] ]] || return 0
    while read -r l; do
        [[ $l == *" "* ]] || l="127.0.0.1 $l"
        echo "LISTEN 0 128 ${l%% *}:$port 0.0.0.0:* ${l#* } ino:1 sk:1"
    done <<<"${listeners[$port]}"
}
conf=/etc/nginx/conf.d/swizzin-user1.autobrr.conf
# upstream <port>: the port nginx connects to for user1's autobrr once its settings give <port>
upstream() {
    nginx_user_upstream user1 autobrr "$1" >/dev/null 2>&1
    grep -oE ':[0-9]+' "$conf" 2>/dev/null
}

check "a port of their own" :10500 "$(upstream 10500)"
check "the same one again" :10500 "$(upstream 10500)"
swizdb set ports/10600 autobrr
listeners[10600]="uid:$(id -u user1)"
check "their app runs on it" :10600 "$(upstream 10600)"

echo "location /ombi { proxy_pass http://127.0.0.1:3000; }" >/etc/nginx/apps/ombi.conf
check "another app's, behind nginx" "" "$(upstream 3000)"
check "written with a zero in front" "" "$(upstream 03000)"
check "a longer port that ends the same" :13000 "$(upstream 13000)"
echo "upstream user2.autobrr { server 127.0.0.1:10700; }" >/etc/nginx/conf.d/swizzin-user2.autobrr.conf
check "another user's" "" "$(upstream 10700)"
swizdb set ports/10800 flood
check "given to another app" "" "$(upstream 10800)"
listeners[10900]="uid:$(id -u user2)"
check "another account listens on it" "" "$(upstream 10900)"
listeners[10901]=""
check "a service of root's listens on it" "" "$(upstream 10901)"
check "below 1024" "" "$(upstream 631)"
listeners[10902]="127.0.0.2 uid:$(id -u user2)"$'\n'"uid:$(id -u user1)"
check "another account beside it, on 127.0.0.2, takes nothing away" :10902 "$(upstream 10902)"
listeners[10903]="* uid:$(id -u user1)"$'\n'"[::1] uid:$(id -u user2)"
check "nor on IPv6" :10903 "$(upstream 10903)"
listeners[10904]="127.0.0.1 uid:$(id -u user2)"$'\n'"0.0.0.0 uid:$(id -u user1)"
check "the one who answers on 127.0.0.1 counts" "" "$(upstream 10904)"
echo "proxy_pass http://127.0.0.1:10905;" >/etc/nginx/sites-enabled/admin-site
listeners[10905]="uid:$(id -u user1)"
check "a site of the admin's own leads to their app too" :10905 "$(upstream 10905)"
echo "proxy_pass http://127.0.0.1:10906;" >/etc/nginx/sites-enabled/admin-site
check "or to something else, which is stopped" "" "$(upstream 10906)"
echo "proxy_pass http://127.0.0.1:10907;" >/etc/nginx/sites-enabled/listenarr
touch /install/.listenarr.lock
listeners[10907]="uid:$(id -u user1)"
check "an app of swizzin's, whose port they took" "" "$(upstream 10907)"

exit "$fails"

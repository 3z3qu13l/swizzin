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
# listener <port>: its line, as ss prints it
listener() {
    [[ -n ${listeners[$1]} ]] || return 0
    echo "LISTEN 0 128 127.0.0.1:$1 0.0.0.0:* users:((\"app\",pid=${listeners[$1]#* },fd=3)) uid:${listeners[$1]% *} ino:1 sk:1"
}
ss() {
    local port=${*: -1}
    echo "ss $port" >>/root/asked
    if [[ $port == sport* ]]; then
        listener "${port##*:}"
    else
        for port in "${!listeners[@]}"; do listener "$port"; done
    fi
}
declare -A unit_user=()
running=
# timeout runs a program, never a function of the test
timeout() { if [[ $2 == systemctl ]]; then "${@:2}"; else command timeout "$@"; fi; }
# a unit there is not has no entry; one without User= runs as root
systemctl() {
    local unit
    case "$*" in
    show*LoadState*User*)
        for unit in "${@:6}"; do
            if [[ -v unit_user[$unit] ]]; then printf '%s\n' "User=${unit_user[$unit]}" LoadState=loaded ""; else printf '%s\n' LoadState=not-found ""; fi
        done
        ;;
    list-units*) [[ -z $running ]] || echo "$running loaded active running x" ;;
    show\ -p\ UID\ --value*) id -u "${unit_user[${*: -1}]}" 2>/dev/null || echo "[not set]" ;;
    enable*) echo "enable ${*: -1}" >>/root/asked ;;
    list-unit-files*)
        echo systemctl >>/root/asked
        for unit in "${@:4}"; do [[ -v unit_user[$unit] ]] && echo "$unit enabled"; done
        ;;
    *) ;;
    esac
}

# kept <entry>...: the ports _local_guard_checked keeps, each with its owner
kept() { printf '%s\n' "$@" | _local_guard_checked 2>/dev/null | awk '{print $1 ":" $2}' | paste -sd ' '; }

check "a user's own port" "10500:user1" "$(kept "10500 user1 autobrr guard user")"
check "below 1024" "" "$(kept "443 user1 autobrr guard user")"
check "an app of the server has it" "9000:master1" "$(kept "9000 master1 seerr guard system" "9000 user1 autobrr guard user")"

echo "proxy_pass http://127.0.0.1:8989;" >/etc/nginx/apps/sonarr.conf
check "an nginx conf hands requests to it" "" "$(kept "8989 user1 autobrr guard user")"

echo "proxy_pass http://[::1]:8990;" >/etc/nginx/sites-enabled/books
check "nor over IPv6" "" "$(kept "8990 user1 autobrr guard user")"
rm /etc/nginx/sites-enabled/books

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

unit_user[webmin]=
check "a stopped service of root's" 0 "$(_local_guard_service_uid 10000 webmin)"
check "a service that is not there" "" "$(_local_guard_service_uid 10000 gone)"
check "Shell In A Box, by the name of its nginx conf" shellinabox "$(app_units shell)"

# the rules, as they are written
id lounge >/dev/null 2>&1 || useradd --system lounge
nft() { :; }
rm -f /etc/nginx/apps/* /etc/nginx/conf.d/*
listeners=()
echo "proxy_pass http://127.0.0.1:3000;" >/etc/nginx/apps/ombi.conf
unit_user[ombi.service]=daemon unit_user[ombi]=daemon
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
connect=$(grep "dport 3000" "$local_guard_file" | grep -oE 'meta skuid.*|reject.*')
www=$(id -u www-data)
fetchers=$(id -u lounge)
min=$(awk '$1 == "UID_MIN" {print $2}' /etc/login.defs) max=$(awk '$1 == "UID_MAX" {print $2}' /etc/login.defs)
check "the users' accounts, but the master's, do not connect to an app without a limit, nor what fetches their feeds" \
    "meta skuid { $(printf '%s\n' 0 "$(id -u daemon)" "$www" "$masteruid" | sort -n | paste -sd, | sed 's/,/, /g') } accept
meta skuid { $fetchers } reject with tcp reset
meta skuid { 0-$((min - 1)), $((max + 1))-65535 } accept
reject with tcp reset" "$connect"
check "only its account answers there" "meta skuid { 0, $(id -u daemon) } accept" "$(grep "sport 3000" "$local_guard_file" | grep -o 'meta skuid.*accept')"
echo "proxy_pass http://127.0.0.1:8989;" >/etc/nginx/apps/sonarr.conf
unit_user[sonarr.service]=master1
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
check "another app: only who answers is checked" "0 1" "$(grep -c "dport 8989" "$local_guard_file") $(grep -c "sport 8989.*accept" "$local_guard_file")"

echo "proxy_pass http://127.0.0.1:31958;" >/etc/nginx/sites-enabled/books
echo "proxy_pass http://127.0.0.1:31958;" >/etc/nginx/sites-enabled/listenarr
unit_user[listenarr.service]=master1 unit_user[books.service]=master1 unit_user[books]=master1 unit_user[listenarr]=master1
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
check "a site of the admin's own on the same port does not open it" 1 "$(grep -c "dport 31958 reject" "$local_guard_file")"

echo "proxy_pass http://127.0.0.1:4533/navidrome;" >/etc/nginx/apps/navidrome.conf
unit_user[navidrome.service]=master1 unit_user[navidrome]=master1
unit_user[jellyfin.service]=daemon unit_user[jellyfin]=daemon
# the conf of a server not upgraded yet, then the new one
for url in https://127.0.0.1:8920 http://127.0.0.1:8096; do
    echo "proxy_pass $url;" >/etc/nginx/apps/jellyfin.conf
    # shellcheck disable=SC2119 # its arguments are optional
    local_guard_update
    check "nginx on $url: the users' accounts reach neither port of Jellyfin" "8096 8920" \
        "$(grep -oP 'tcp dport \K(8096|8920)(?= reject)' "$local_guard_file" | sort | paste -sd ' ')"
done
check "nor Navidrome's, which believes the address nginx sends" 1 "$(grep -c "tcp dport 4533 reject" "$local_guard_file")"
check "nginx and the master do" "meta skuid { $(printf '%s\n' 0 "$www" "$masteruid" | sort -n | paste -sd, | sed 's/,/, /g') } accept" \
    "$(grep "dport 4533" "$local_guard_file" | grep -oE 'meta skuid.*' | head -n 1)"

# Jellyfin disabled for Emby, on the same port, its nginx conf still there
unit_user["emby-server"]=user2
on=jellyfin
_local_guard_media_on() { [[ $1 == "$on" ]]; }
# media <app being installed>...: "<port>:<uid>" of the ports of these two
media() { _local_guard_nginx_apps "$@" | awk '$3 == "emby" || $3 == "jellyfin" {print $1 ":" $2 ":" $3}' | sort -t: -k3,3 -k1,1 | paste -sd ' '; }
daemonuid=$(id -u daemon)
check "Jellyfin runs: both ports are its own" "8096:$daemonuid:jellyfin 8920:$daemonuid:jellyfin" "$(media)"
check "Emby being installed gets the port" "8096:$uid2:emby" "$(media emby)"
on=emby
check "and keeps it" "8096:$uid2:emby" "$(media)"
echo "proxy_pass http://127.0.0.1:8096/;" >/etc/nginx/apps/emby.conf
on=jellyfin
check "back to Jellyfin, Emby's conf still there" "$daemonuid" "$(media | grep -oE '8096:[0-9]+' | cut -d: -f2 | sort -u)"
on=none
check "both stopped by hand: each keeps its own" "8096:$uid2:emby 8096:$daemonuid:jellyfin 8920:$daemonuid:jellyfin" "$(media)"
rm -f /etc/nginx/apps/emby.conf

rm -f /root/asked
echo "# no port" >/etc/nginx/apps/empty.conf
listeners[3000]="$uid2 999999999"
(_local_guard_nginx_apps) >/dev/null
check "systemd and ss asked once for all the confs" "ss -Hltnep systemctl" "$(sort /root/asked | paste -sd ' ')"

# the users' own instances
rm -f /etc/nginx/apps/* /etc/nginx/sites-enabled/* /root/asked "$local_guard_link"
listeners=()
touch /install/.autobrr.lock /install/.organizr.lock
id swizzin-organizr >/dev/null 2>&1 || useradd --system swizzin-organizr
port=12000
for name in master1 user1 user2; do
    _as_user "$name" mkdir -p "/home/$name/.config/autobrr"
    port=$((port + 1))
    echo "port = $port" | _as_user "$name" tee "/home/$name/.config/autobrr/config.toml" >/dev/null
done
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
# connects <port>: the accounts that connect to it
connects() { grep "dport $1 meta" "$local_guard_file" | grep -oP 'skuid { \K[^}]+(?= })'; }
sorted() { printf '%s\n' "$@" | sort -n | paste -sd, | sed 's/,/, /g'; }
check "a user's instance: root, nginx and them" "$(sorted 0 "$www" "$uid1")" "$(connects 12002)"
check "another user's: not the first" "$(sorted 0 "$www" "$uid2")" "$(connects 12003)"
check "the master's: Organizr's page too" "$(sorted 0 "$www" "$masteruid" "$(id -u swizzin-organizr)")" "$(connects 12001)"
check "ss asked once for all the ports" 1 "$(grep -c '^ss' /root/asked)"
check "the service enabled" "enable swizzin-local-guard" "$(grep enable /root/asked)"
rm -f /root/asked
mkdir -p "${local_guard_link%/*}"
ln -sfn "$local_guard_unit" "$local_guard_link"
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
check "not again when it is" "" "$(grep enable /root/asked)"
check "each pass asks who listens again" 1 "$(grep -c '^ss' /root/asked)"
check "the ports of one user, for box deluser" "autobrr 12002" "$(local_guard_user_ports user1)"
listeners[12002]="$uid2 1"
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update 2>/dev/null
check "a listener that came since the last pass is seen" "" "$(connects 12002)"
listeners=()
rm -f /install/.autobrr.lock /install/.organizr.lock
check "an app neither installed nor running" "" "$(local_guard_user_ports user1)"
running=autobrr@user2.service
check "one that runs, its install failed" "autobrr 12002" "$(local_guard_user_ports user1)"
running=

# a listener in a system service: a process of this test, given its cgroup file (systemd does not run in the CI)
sleep 300 &
pid=$!
: >/root/cgroup
mount --bind /root/cgroup "/proc/$pid/cgroup"
id books >/dev/null 2>&1 || useradd books
unit_user[sonarr]=daemon unit_user[vault.service]=books unit_user[own.service]=user2 unit_user[cron.service]=
# answers <account> <unit>: who answers on Sonarr's port when this account listens there, in this unit
answers() {
    listeners[12500]="$(id -u "$1") $pid"
    echo "0::/system.slice/$2" >/root/cgroup
    id -nu "$(_local_guard_service_uid 12500 sonarr)"
}
check "a system account that listens, in a system service" www-data "$(answers www-data other.service)"
check "the master" master1 "$(answers master1 other.service)"
check "root" root "$(answers root other.service)"
check "the account a service is for" books "$(answers books vault.service)"
check "a user, in a service that runs what users ask: Sonarr's own account" daemon "$(answers user2 cron.service)"
check "any person's account there" daemon "$(answers books cron.service)"
check "a user, in a service of their own" daemon "$(answers user2 own.service)"
check "a user, in their instance of an app" daemon "$(answers user2 system-autobrr.slice/autobrr@user2.service)"
umount "/proc/$pid/cgroup"
kill "$pid"
listeners=()

# Dispatcharr's Redis, which no nginx conf names
touch /install/.dispatcharr.lock
mkdir -p /opt/dispatcharr
echo "REDIS_PORT=17272" >/opt/dispatcharr/dispatcharr.env
# shellcheck disable=SC2119 # its arguments are optional
local_guard_update
check "only the master connects to it, and answers there" "1 meta skuid { 0, $masteruid } accept" \
    "$(grep -c "dport 17272 reject" "$local_guard_file") $(grep "sport 17272" "$local_guard_file" | grep -o 'meta skuid.*accept')"

exit "$fails"

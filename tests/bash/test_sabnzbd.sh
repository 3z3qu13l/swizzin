#!/bin/bash
# SABnzbd's address behind nginx and without it: the news servers of sabnzbd.ini keep their own
# shellcheck disable=SC2329 # the commands it stands in for are called by the script and functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
# shellcheck source=sources/functions/sabnzbd
. /etc/swizzin/sources/functions/sabnzbd

# for the nginx script, run as box runs it
nginx() { :; }
systemctl() { :; }
export -f nginx systemctl

ini=/home/master1/.config/sabnzbd/sabnzbd.ini
runuser -u master1 -- mkdir -p "${ini%/*}"
runuser -u master1 -- tee "$ini" >/dev/null <<'INI'
__version__ = 19
[misc]
host = 0.0.0.0
port = 65080
username = "master1"
password = "secret"
inet_exposure = 0
url_base = ""
[servers]
[[news.example.com]]
name = news.example.com
host = news.example.com
[[local tunnel]]
host = 127.0.0.1
[[backup.example.org]]
host = backup.example.org
url_base = ""
INI

servers() { sed -n '/^\[servers\]$/,$ s/^host = //p' "$ini" | paste -sd ' '; }
misc() { sed -n "/^\[misc\]\$/,/^\[/ s/^$1 = //p" "$ini"; }
kept="news.example.com 127.0.0.1 backup.example.org"

check_rc "the nginx script" 0 bash /etc/swizzin/scripts/nginx/sabnzbd.sh
check "behind nginx, on 127.0.0.1" 127.0.0.1 "$(misc host)"
check "under /sabnzbd" '"/sabnzbd"' "$(misc url_base)"
check "open to visitors from outside, who get its login page" 4 "$(misc inet_exposure)"
check "the news servers keep their address" "$kept" "$(servers)"

sed -i 's/^inet_exposure = .*/inet_exposure = 2/' "$ini"
check_rc "the nginx script again" 0 bash /etc/swizzin/scripts/nginx/sabnzbd.sh
check "the admin's own choice stays" 2 "$(misc inet_exposure)"

sed -i 's/^inet_exposure = .*/inet_exposure = 4/' "$ini"
check_rc "box remove nginx" 0 sabnzbd_off_nginx
check "closed again to visitors from outside" 0 "$(misc inet_exposure)"
check "back on every address" 0.0.0.0 "$(misc host)"
check "the news servers keep their address then too" "$kept" "$(servers)"

exit "$fails"

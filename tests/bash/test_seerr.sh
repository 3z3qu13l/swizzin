#!/bin/bash
# scripts/nginx/seerr.sh: once Seerr's setup is done, its timer stops only when the conf without the site password is written
# shellcheck disable=SC2329 # the commands it stands in for are called by the script tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

conf=/etc/nginx/sites-enabled/seerr
data=/home/master1/.config/seerr
mkdir -p "$data" /etc/nginx/snippets
echo '{}' >"$data/settings.json"
printf '%s\n' '[Service]' 'Environment=PORT=12345' >/etc/systemd/system/seerr.service
printf '%s\n' 'server {' '  ssl_certificate /a.pem;' '  ssl_certificate_key /a.key;' '}' >/etc/nginx/sites-enabled/default
# as during an install, there is no timer to stop
systemctl() { echo "$*" >>/root/systemctl && return 1; }
# whether the setup is done, which node reads in the settings as the master
setpriv() { [[ -f /root/done ]]; }
# refuses the open conf while /root/refuse is there
nginx() {
    [[ $1 != -v ]] || echo "nginx version: nginx/1.28.0" >&2
    [[ ! -f /root/refuse ]] || ! grep -qs "auth_basic off" "$conf"
}
ss() { :; }
export conf
export -f systemctl setpriv nginx ss
# run_it: runs the script; prints its exit code, the password in the conf (asked, open) and whether the timer was stopped
run_it() {
    : >/root/systemctl
    bash /etc/swizzin/scripts/nginx/seerr.sh >/dev/null 2>&1
    echo "$? $(grep -oE 'auth_basic (off|")' "$conf" | sed 's/.*off/open/; s/.*"/asked/') $(grep -c 'disable.*seerr-setup.timer' /root/systemctl 2>/dev/null)"
}

check "the setup not done: the site password, the timer goes on" "0 asked 0" "$(run_it)"
touch /root/done /root/refuse
check "done, a conf nginx refuses: the timer tries again" "1 asked 0" "$(run_it)"
rm /root/refuse
check "done and written: open, the timer stopped" "0 open 1" "$(run_it)"
# the tests that follow share this /etc
rm -f "$conf" /root/done /root/systemctl /etc/systemd/system/seerr.service /etc/nginx/sites-enabled/default

exit "$fails"

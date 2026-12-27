#!/bin/bash
# A conf nginx refuses goes back as it was (sources/functions/nginx), and what box update edits in every site stays a site
# (scripts/update/nginx.sh)
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

apps=/etc/nginx/apps/test
mkdir -p "$apps"
# nginx -t: refuses the config while one of the files says "bad"
nginx_config_ok() { ! grep -rqs bad "$apps"; }
write() {
    echo "$1" >"$apps/one.conf"
    echo "$1" >"$apps/two.conf"
}
# edit <text>: writes it in both confs through nginx_edit_confs; prints its exit code, then the confs
edit() {
    nginx_edit_confs "the test" "$apps/one.conf" "$apps/two.conf" -- write "$1" >/dev/null 2>&1
    echo "$? $(cat "$apps/one.conf" "$apps/two.conf" 2>/dev/null | paste -sd ' ')"
}

check "new confs nginx refuses are deleted" "1 " "$(edit bad)"
check "accepted ones are written" "0 old old" "$(edit old)"
chmod 640 "$apps/one.conf"
check "refused ones go back as they were" "1 old old" "$(edit bad)"
check "with their mode" 640 "$(stat -c %a "$apps/one.conf")"
half() { echo new >"$apps/one.conf" && return 1; }
check_rc "a command that fails halfway" 1 nginx_edit_confs "the test" "$apps/one.conf" -- half
check "changes nothing" old "$(cat "$apps/one.conf")"
echo bad >"$apps/other.conf"
check "refused because of another file, before too: the change stays" "0 new new" "$(edit new)"
rm -f "$apps/other.conf"
check "no copy left behind" "" "$(find /root -maxdepth 1 -name '.swizzin-nginx.*')"

nginx_app_conf "$apps/one.conf" App <<<"from stdin"
check "an app's conf from stdin" "from stdin" "$(cat "$apps/one.conf")"
check_rc "an empty one is refused" 1 nginx_app_conf "$apps/one.conf" App </dev/null
check "and changes nothing" "from stdin" "$(cat "$apps/one.conf")"

# an install without nginx, over settings kept from behind nginx or not
kept=$apps/kept.ini
app_off_nginx() { _reopen App http://server:1/app/ app root "$kept" sed 's/^host = 127\.0\.0\.1$/host = 0.0.0.0/'; }
# opened <host>: installs over a config with that host; prints the host it has then, and the address the install gave
opened() {
    echo "host = $1" >"$kept"
    nginx_none_open app App http://server:1 >/root/out 2>&1
    echo "$(cat "$kept") $(grep -oE 'http://server:1(/app/)?' /root/out | paste -sd ' ')"
}
check "kept from behind nginx: open again" "host = 0.0.0.0 http://server:1/app/" "$(opened 127.0.0.1)"
check "already open" "host = 0.0.0.0 http://server:1" "$(opened 0.0.0.0)"
check "the admin's own address stays" "host = 10.0.0.1 http://server:1" "$(opened 10.0.0.1)"
check "box remove nginx says so" 1 "$(app_off_nginx 2>&1 | grep -c "keeps the address")"
rm -f "$kept"

# its functions only: without the lock it updates nothing
rm -f /install/.nginx.lock
# shellcheck source=scripts/update/nginx.sh
. /etc/swizzin/scripts/update/nginx.sh
site=/etc/nginx/test-site
link=/etc/nginx/sites-enabled/test-site
# shellcheck disable=SC2016 # nginx's variables
printf '%s\n' 'server {' '  listen 80;' '  return 301 https://$host$request_uri;' '}' 'server { # one {' \
    '  listen 443 ssl http2;' '  listen [::]:443 ssl http2 default_server;' '  location / {' '  }' '}' >"$site"
ln -sf "$site" "$link"
check_rc "http2 moves off the listen lines" 0 _nginx_http2_edit "$link"
check "to one line of its server block" "listen 80; listen 443 ssl; http2 on; listen [::]:443 ssl default_server;" \
    "$(grep -E '^ *(listen|http2)' "$site" | sed 's/^ *//' | paste -sd ' ')"
check "the site stays a link" "$site" "$(readlink "$link")"
printf '%s\n' 'server {' '  listen 443 ssl http2;' >"$site"
check_rc "a site whose braces do not match" 1 _nginx_http2_edit "$site"
check "is left alone" 1 "$(grep -c 'ssl http2;' "$site")"
open=('http { # {')
# logs <line>...: with these lines in the http block of nginx.conf, the log lines of a site of swizzin's
logs() {
    printf '%s\n' '# access_log none;' 'stream {' '    access_log /stream.log basic;' '}' "${open[@]}" "$@" '    server {' '        access_log /nested.log;' '    }' '}' >/etc/nginx/nginx.conf
    nginx_access_log | sed 's/^ *//' | grep -v swizzin_refused
}
check "nginx's usual log, without the keys" "access_log /var/log/nginx/access.log swizzin_access;" "$(logs '	access_log /var/log/nginx/access.log;')"
check "with the refused logins" 2 "$(nginx_access_log | grep -c swizzin_refused)"
check "the admin's second log stays" "access_log /var/log/nginx/access.log swizzin_access;
access_log syslog:server=unix:/dev/log main;" "$(logs 'access_log /var/log/nginx/access.log;' 'access_log syslog:server=unix:/dev/log main;')"
check "their own format too" "access_log /var/log/nginx/access.log main;" "$(logs 'access_log /var/log/nginx/access.log main;')"
check "not a line cut in two" "" "$(logs 'access_log /var/log/nginx/access.log' '    main;')"
open=(http '{')
check "the brace on its own line" "access_log off;" "$(logs 'access_log off;')"
check "and no log at all" "access_log off;" "$(logs 'access_log off;')"
rm -f /etc/nginx/nginx.conf /etc/nginx/conf.d/swizzin.login-limit.conf

# the tests that follow share this /etc
rm -f "$apps/one.conf" "$apps/two.conf" "$site" "$link"
rmdir "$apps"

exit "$fails"

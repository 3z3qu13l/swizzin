#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "znc" || BAD=true

# the first listener only: a config can have several
port=$(_as_user znc grep -i -m1 "Port =" /home/znc/.znc/configs/znc.conf | awk '{print $3}')
check_port "$port" || BAD=true

# its web admin, on the same listener unless AllowWeb is off there, shows its login form without a session
conf=$(_as_user znc sed -n '/<Listener/,/<\/Listener>/p' /home/znc/.znc/configs/znc.conf | sed '/<\/Listener>/q')
if [[ $port =~ ^[0-9]+$ ]] && ! grep -qiE '^\s*AllowWeb\s*=\s*false' <<< "$conf"; then
    scheme=http
    grep -qiE '^\s*SSL\s*=\s*true' <<< "$conf" && scheme=https
    check_login_form "ZNC" "${scheme}://127.0.0.1:${port}/" 'name="pass"' -k || BAD=true
fi

check_app_jail znc "run box remove znc (answer no: its settings stay), then box install znc" || BAD=true

evaluate_bad "znc"

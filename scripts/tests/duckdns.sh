#!/usr/bin/env bash
# Duck DNS tests: its cron job and DuckDNS's answer to the last update, without contacting DuckDNS

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

if ! crontab -l 2> /dev/null | grep -q "/opt/duckdns/duck.sh"; then
    echo_warn "No cron job runs /opt/duckdns/duck.sh"
    BAD=true
fi

if [[ $(cat /opt/duckdns/duck.log 2> /dev/null) != "OK" ]]; then
    echo_warn "DuckDNS refused the last update: /opt/duckdns/duck.log does not say OK"
    BAD=true
fi

evaluate_bad "duckdns"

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
# the cron job runs every 5 minutes, and a failed update leaves the last answer there. Not in the first minutes after
# a boot: the answer is from before it
elif [[ -z $(find /opt/duckdns/duck.log -mmin -15) ]] && (($(cut -d. -f1 /proc/uptime) > 900)); then
    echo_warn "The last update DuckDNS answered is from $(date -r /opt/duckdns/duck.log '+%F %H:%M'): is cron running, and does this server reach www.duckdns.org?"
    BAD=true
fi

evaluate_bad "duckdns"

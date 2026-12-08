#!/bin/bash
# Duck DNS: curl checks DuckDNS's certificate, the script holding the token is readable by root only, a refused install leaves nothing

duckScript=/opt/duckdns/duck.sh
if [[ ! -f /install/.duckdns.lock ]] && [[ -f $duckScript ]] && [[ $(cat /opt/duckdns/duck.log 2> /dev/null) == "OK" ]]; then
    # the old install added the cron job before its first update: a transient failure left a working setup without a lock
    touch /install/.duckdns.lock
fi

if [[ -f /install/.duckdns.lock ]]; then
    if [[ -f $duckScript ]]; then
        sed -i 's/curl -k /curl -sS /' $duckScript
        chmod 600 $duckScript
    fi
elif [[ -e $duckScript ]] || crontab -l 2> /dev/null | grep -q /opt/duckdns/; then
    rm -rf /opt/duckdns
    crontab -l 2> /dev/null | grep -v /opt/duckdns/ | crontab -
    echo_info "Removed /opt/duckdns and its cron job: a Duck DNS install refused by DuckDNS left them without a lock"
fi

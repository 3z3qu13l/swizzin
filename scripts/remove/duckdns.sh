#! /bin/bash
#duckdns yeeter
#flying_sausages 2020 swizzin gplv3 respect mah autooritah
# shellcheck disable=SC2154

subdomain=$(sed -n 's/^subdomain=//p' /opt/duckdns/duck.sh | head -1)
token=$(sed -n 's/^token=//p' /opt/duckdns/duck.sh | head -1)

echo_progress_start "Clearing set IP for $subdomain.duckdns.org... "
echo url="https://www.duckdns.org/update?domains=$subdomain&token=$token&clear=true" | curl -sS --connect-timeout 10 --max-time 30 -K - >> "$log" 2>&1
echo_progress_done

rm -rf /opt/duckdns
crontab -l | grep -v '/opt/duckdns' | crontab -

rm /install/.duckdns.lock

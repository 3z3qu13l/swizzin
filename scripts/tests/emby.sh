#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "emby-server" || BAD=true
check_port "emby" || BAD=true
check_port_curl "emby" || BAD=true
# its own login is the only one, nginx asks none
check_login_asked "Emby" "http://127.0.0.1:8096/emby/System/Configuration" || BAD=true
# while its first-run wizard is open, its first visitor makes the admin account
if ! grep -q '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /var/lib/emby/config/system.xml 2> /dev/null; then
    echo_warn "Emby's first-run wizard is still open: finish it now at /emby, whoever does it first becomes Emby's admin"
    BAD=true
fi
check_nginx --open "emby" || BAD=true
# behind nginx Emby refuses every client but 127.0.0.1 (scripts/nginx/emby.sh). This server's own addresses always count
# as local to it, so its settings are read instead of a request
if [[ -f /install/.nginx.lock ]]; then
    emby_xml=/var/lib/emby/config/system.xml
    remote=$(xml_value EnableRemoteAccess 2> /dev/null < "$emby_xml")
    headers=$(xml_value ProxyHeaderMode 2> /dev/null < "$emby_xml")
    subnets=$(tr -d ' \t\r\n' < "$emby_xml")
    if [[ $remote != false || $headers != None ||
        $subnets != *'<LocalNetworkSubnets><string>127.0.0.1/32</string></LocalNetworkSubnets>'* ]]; then
        echo_warn "Emby answers every address on port 8096, over plain HTTP: run bash /etc/swizzin/scripts/nginx/emby.sh"
        BAD=true
    fi
fi

evaluate_bad "emby"

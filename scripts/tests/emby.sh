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
check_login_limit "Emby" emby/Users/AuthenticateByName{,/,.json} emby/mediabrowser/Users/AuthenticateByName emby/Users/0/Authenticate emby/Users/ForgotPassword || BAD=true
# behind nginx other machines are refused on port 8096 by the firewall (local_guard_update) and by Emby itself
# (scripts/nginx/emby.sh). A request from this server goes through lo, which both let in: the rule and the settings
# are read instead
if [[ -f /install/.nginx.lock ]]; then
    # their accounts could try the master's password there, where nginx's limit does not apply
    check_local_guard "Emby" 8096 || BAD=true
    if ! nft list table inet swizzin_local 2> /dev/null | grep -qE '^\s*iifname != "lo" tcp dport .*\b8096\b.* reject'; then
        echo_warn "Other machines reach Emby on port 8096, over plain HTTP: no firewall rule refuses them (box update writes it; journalctl -u swizzin-local-guard)"
        BAD=true
    fi
    emby_xml=/var/lib/emby/config/system.xml
    remote=$(xml_value EnableRemoteAccess 2> /dev/null < "$emby_xml")
    headers=$(xml_value ProxyHeaderMode 2> /dev/null < "$emby_xml")
    subnets=$(tr -d ' \t\r\n' < "$emby_xml")
    if [[ $remote != false || $headers != None ||
        $subnets != *'<LocalNetworkSubnets><string>127.0.0.1/32</string></LocalNetworkSubnets>'* ]]; then
        echo_warn "Emby's own settings let other machines in on port 8096, over plain HTTP: run bash /etc/swizzin/scripts/nginx/emby.sh"
        BAD=true
    fi
fi

evaluate_bad "emby"

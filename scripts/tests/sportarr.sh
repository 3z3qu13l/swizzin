#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

check_service "sportarr" || BAD=true
check_port_curl "$(sportarr_port)" || BAD=true
check_login_guard "Sportarr" "$(sportarr_port)" || BAD=true
# its API, which nginx opens without the site password, takes its API key or login only. At its UrlBase: /sportarr
# behind nginx, none without
base=$(_as_user "$(_get_master_username)" cat "$(_sportarr_datadir)/config.xml" 2> /dev/null | xml_value UrlBase 2> /dev/null)
check_login_asked "Sportarr" "$(local_base_url "$(sportarr_port)" "$base")api/v1/system/status" || BAD=true
check_nginx "sportarr" || BAD=true
# its two ways in with the password: its login page's, and Basic on its whole API
check_login_limit "Sportarr" sportarr/api/login{,/} || BAD=true
check_refused_banned "Sportarr" sportarr/api/v1/system/status -H $'Authorization:\tBasic eDp4' || BAD=true

evaluate_bad "sportarr"

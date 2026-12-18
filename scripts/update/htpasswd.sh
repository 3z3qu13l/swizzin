#!/bin/bash
# Web logins written by htpasswd's default, apr1-MD5, which is quick to crack: written again with SHA-512 crypt from each
# swizzin user's password. Only a line that matches that password is changed: one set by hand stays as it is

[[ -f /etc/htpasswd ]] || exit 0
moved=()
for u in $(_get_user_list); do
    for f in /etc/htpasswd /etc/htpasswd.d/htpasswd."$u"; do
        [[ -f $f ]] || continue
        old=$(awk -F: -v u="$u" '$1 == u {print $2; exit}' "$f")
        # shellcheck disable=SC2016 # a literal hash prefix
        [[ $old == '$apr1$'* ]] || continue
        pass=$(_get_user_password "$u") || continue
        # shellcheck disable=SC2016 # a literal hash prefix
        salt=${old#'$apr1$'}
        salt=${salt%%'$'*}
        # shellcheck disable=SC2154 # log is exported by globals.sh
        [[ $(printf '%s\n' "$pass" | openssl passwd -apr1 -salt "$salt" -stdin 2>> "$log") == "$old" ]] || continue
        if printf '%s\n' "$pass" | _htpasswd_set "$f" "$u"; then
            moved+=("$f")
        else
            echo_warn "Could not write the web login of $u in $f again (see $log)"
        fi
    done
done
pass=""
((${#moved[@]})) && echo_info "Web logins now stored with SHA-512 crypt: ${moved[*]}"
exit 0

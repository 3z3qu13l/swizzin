#!/bin/bash
# shellcheck disable=SC2154 # swizzin_users_dir and swizzin_user_regex are exported by sources/functions/users
# The users' password files leave /root, where any *.info file counted as a user, for their own folder, and the system
# files named after a user get a swizzin- prefix, where a user's name could be a file a package ships. First of the
# update scripts: the others read the users and these files under their new names. What is not swizzin's stays, with a
# warning

master=$(_get_master_username 2> /dev/null)
left=()
for f in /root/*.info; do
    [[ -e $f || -L $f ]] || continue
    name=${f##*/}
    name=${name%.info}
    if [[ -f $f && ! -L $f && $name =~ $swizzin_user_regex && $(head -n 1 "$f" | cut -d: -f1) == "$name" ]] &&
        id -u "$name" > /dev/null 2>&1 && ! _system_account "$name"; then
        if [[ $name == "$master" ]]; then
            # box chpasswd wrote the master's twice: /root/.master.info is the one kept
            if cmp -s "$f" /root/.master.info; then rm -f "$f"; else left+=("$f"); fi
            continue
        fi
        target=$(_user_info_file "$name")
        (umask 077 && mkdir -p "$swizzin_users_dir")
        # one already there was written by box adduser or chpasswd since: it is the current one, a copy of it goes
        if [[ -e $target ]]; then
            if cmp -s "$f" "$target"; then
                rm -f "$f"
                continue
            fi
        elif chmod 600 "$f" && mv "$f" "$target"; then
            continue
        fi
    fi
    left+=("$f")
done
((${#left[@]})) && echo_warn "Left in /root, not moved to ${swizzin_users_dir}: not a swizzin user's password file, or that user has one there already: ${left[*]}"

reload=
for u in $(_get_user_list); do
    old=/etc/tmpfiles.d/$u.conf
    new=$(_user_tmpfiles "$u")
    if [[ -f $old && ! -L $old ]]; then
        # swizzin's lines only: box adduser's folder and rTorrent's socket entries
        if grep -qvE "^((D|a\+) /(var/)?run/${u} .*)?$" "$old"; then
            echo_warn "$old holds entries that are not swizzin's: move swizzin's /run/${u} lines to $new by hand"
        elif [[ -e $new ]]; then
            rm -f "$old"
        else
            mv "$old" "$new"
        fi
    fi
    old=/etc/sudoers.d/$u
    new=/etc/sudoers.d/$(_user_sudoers "$u")
    if [[ -f $old && ! -L $old ]] && grep -qsF "/usr/local/bin/swizzin/box chpasswd ${u}" "$old"; then
        if [[ -e $new ]]; then
            rm -f "$old"
        elif mv "$old" "$new" && ! visudo -cq > /dev/null 2>&1; then
            mv "$new" "$old"
            echo_warn "sudo refuses its configuration with $new: $old keeps its name (visudo -c)"
        fi
    fi
    for app in autobrr deluge flood qbittorrent qui transmission; do
        old=/etc/nginx/conf.d/$u.$app.conf
        new=$(_user_nginx_conf "$u" "$app")
        [[ -f $old && ! -L $old ]] || continue
        if [[ -e $new ]]; then rm -f "$old"; else mv "$old" "$new"; fi
        reload=1
    done
done
if [[ -n $reload && -f /install/.nginx.lock ]]; then
    if nginx -t > /dev/null 2>&1; then
        systemctl reload nginx
    else
        echo_warn "The nginx config is invalid (nginx -t), nginx was not reloaded"
    fi
fi
exit 0

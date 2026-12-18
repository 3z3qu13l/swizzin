#!/bin/bash
# shellcheck disable=SC2154 # swizzin_users_dir and swizzin_user_regex are exported by sources/functions/users
# The users' password files leave /root, where any *.info file counted as a user, for their own folder. First of the
# update scripts: the others read the users from there. A file that is not a swizzin user's stays, with a warning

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
exit 0

#!/bin/bash
# The sudo rules swizzin wrote before let their commands run as any account, and quota with any argument: written
# again, through visudo, where they still have that form

for u in $(_get_user_list); do
    if grep -qs '^[^#]*= (ALL) NOPASSWD: SWIZZIN_' "/etc/sudoers.d/$(_user_sudoers "$u")"; then
        _write_user_sudoers "$u" && echo_info "Sudo rule of $u now runs its commands as root only"
    fi
done

if [[ -f /install/.quota.lock ]] && grep -qs '^Cmnd_Alias *QUOTA = /usr/bin/quota$' /etc/sudoers.d/quota; then
    #shellcheck source=sources/functions/quota
    . /etc/swizzin/sources/functions/quota
    quota_sudoers && echo_info "The quota sudo rule now allows quota -wu <user> only"
fi
exit 0

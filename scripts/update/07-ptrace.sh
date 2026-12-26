#!/bin/bash
# Lets a program debug only its own children (kernel.yama.ptrace_scope = 1, Ubuntu's default; Debian's is 0), at setup and
# at each box update. With 0, a user can take over any program that runs under their account: those box starts for them
# in root's terminal, where it then types commands as root (before Linux 6.2) or reads what root types; or, as www-data, read
# the memory of nginx, with swizdash's token. root still debugs everything. Left alone when it is already 1 or more, or when
# the admin sets it in a file of their own
conf=/etc/sysctl.d/60-swizzin-ptrace.conf
# its name when only swizdash set it
old=/etc/sysctl.d/60-swizdash-ptrace.conf
current=$(sysctl -n kernel.yama.ptrace_scope 2> /dev/null)
if [[ -f $old ]] || { [[ $current == 0 ]] && ! grep -qsE '^\s*kernel[./]yama[./]ptrace_scope' /etc/sysctl.conf /etc/sysctl.d/*.conf; }; then
    printf '%s\n' "# written by swizzin, see scripts/update/07-ptrace.sh" "kernel.yama.ptrace_scope = 1" > "$conf"
    rm -f "$old"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    if [[ $current == 0 ]] && ! sysctl -q -p "$conf" >> "$log" 2>&1; then
        rm -f "$conf"
        echo_warn "Could not set kernel.yama.ptrace_scope to 1 (a container's host decides it): a user of this server can take over the programs box runs under their account"
    fi
fi

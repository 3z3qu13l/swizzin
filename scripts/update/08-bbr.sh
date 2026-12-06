#!/bin/bash
# Turns on BBR congestion control with the fq queue, once per server (setup.sh and box update).
# The kernel default, cubic, slows down hard on every lost packet; BBR keeps uploads to far peers fast.
# Once only: an admin who deletes the file, or already chose another algorithm, keeps that choice.
# Skipped where the kernel has no BBR or a container refuses the setting.
done_marker=/install/.bbr.done
conf=/etc/sysctl.d/60-swizzin-bbr.conf
[[ -f $done_marker ]] && exit 0
# cubic can be the admin's own choice too, in a file the boot reads after this one
if [[ $(sysctl -n net.ipv4.tcp_congestion_control 2> /dev/null) == cubic ]] &&
    ! grep -qsE '^\s*net\.(ipv4\.tcp_congestion_control|core\.default_qdisc)\b' /etc/sysctl.conf /etc/sysctl.d/*.conf; then
    modprobe -q tcp_bbr 2> /dev/null
    if grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2> /dev/null; then
        printf '%s\n' "net.core.default_qdisc = fq" "net.ipv4.tcp_congestion_control = bbr" > "$conf"
        if sysctl -q -p "$conf" > /dev/null 2>&1; then
            echo_info "TCP congestion control set to BBR ($conf)"
        else
            # a container can take the congestion control and refuse the qdisc: undo the half applied
            rm -f "$conf"
            sysctl -qw net.ipv4.tcp_congestion_control=cubic 2> /dev/null
        fi
    fi
fi
touch "$done_marker"

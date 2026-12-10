#!/usr/bin/env bash
# Quota tests: user quotas are on for the mount the install chose (/install/.quota.lock holds root or home)

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

mnt=/
[[ $(cat /install/.quota.lock 2> /dev/null) == home ]] && mnt=/home
quotaon -pu "$mnt" 2>&1 | tee -a "$log" | grep -q " is on" || {
    echo_warn "User quotas are not on for $mnt (quotaon -pu $mnt)"
    BAD=true
}

evaluate_bad "quota"

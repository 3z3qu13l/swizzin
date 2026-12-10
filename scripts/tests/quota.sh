#!/usr/bin/env bash
# Quota tests: user quotas are on for the mount the install chose (/install/.quota.lock holds root or home)

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/quota
. /etc/swizzin/sources/functions/quota

mnt=$(quota_mount)
quota_on "$mnt" || {
    echo_warn "User quotas are not on for $mnt (quotaon -pu $mnt)"
    BAD=true
}

evaluate_bad "quota"

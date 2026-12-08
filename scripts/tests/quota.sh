#!/usr/bin/env bash
# Quota tests: no service, port or page, the kernel must have user quotas on for the mount point

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/quota
. /etc/swizzin/sources/functions/quota

mnt=$(quota_mount)
if ! quota_on "$mnt"; then
    echo_warn "User quotas are off for $mnt, see quotaon -pu $mnt"
    BAD=true
fi

evaluate_bad "quota"

#!/bin/bash
# Sourced by the tests, which tests/bash/run.sh runs: swizzin's functions, three swizzin users and the checks

# no colours, no $log noise
export TERM=dumb
# shellcheck source=sources/globals.sh
. /etc/swizzin/sources/globals.sh
# shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

fails=0

# check <name> <expected> <got>
check() {
    if [[ $2 == "$3" ]]; then
        echo "ok   $1"
    else
        printf 'FAIL %s\n  expected: %s\n  got:      %s\n' "$1" "$2" "$3"
        # shellcheck disable=SC2034 # the exit code of each test
        fails=1
    fi
}

# check_rc <name> <expected exit code> <command...>
check_rc() {
    "${@:3}" >/dev/null 2>&1
    check "$1" "$2" "$?"
}

# made once: the accounts are in run.sh's copy of /etc
for name in master1 user1 user2; do
    id "$name" >/dev/null 2>&1 || useradd -m -s /bin/bash "$name"
done
echo "master1:Master-pw" >/root/.master.info
echo "user1:Pw one" >/root/.swizzin/users/user1.info
echo "user2:Pw:two" >/root/.swizzin/users/user2.info

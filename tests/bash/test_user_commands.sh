#!/bin/bash
# sources/functions/users: a user cannot hold up box update; sources/functions/utils: settings kept from behind nginx

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

shinkro=$(printf 'Host = "127.0.0.1"\nPort = 1\n')
peruser_open_filter shinkro
check "shinkro back on every address" $'Host = "0.0.0.0"\nPort = 1' "$("${peruser_open[@]}" <<<"$shinkro")"
peruser_open_filter autobrr
check "autobrr too, at the root of its port" $'host = "0.0.0.0"\nbaseUrl = "/"' "$("${peruser_open[@]}" <<<$'host = "127.0.0.1"\nbaseUrl = "/autobrr/"')"
check "an address of the admin's stays" 'host = "10.0.0.1"' "$("${peruser_open[@]}" <<<'host = "10.0.0.1"')"

# shellcheck disable=SC2016 # the text of the script
check "box upgrade, which runs box update first, keeps no limit" 1 "$(grep -c '(_limit_user_commands && exec bash "$f")' /etc/swizzin/scripts/box)"
# the variable is read by the runuser the function exports
# shellcheck disable=SC2034
user_limit=2
_limit_user_commands
rm -f /home/user1/fifo
_as_user user1 mkfifo /home/user1/fifo
start=$SECONDS
_as_user user1 cat /home/user1/fifo >/dev/null 2>&1
check "a read that never ends is ended" 1 "$((SECONDS - start < 6))"
start=$SECONDS
# shellcheck disable=SC2016 # the user's sh expands it
_as_user user1 sh -c 'kill -STOP $$' >/dev/null 2>&1
check "a process its user stopped too" 1 "$((SECONDS - start < 6))"
start=$SECONDS
# a process in a session of its own, which the signals of root's timeout do not reach
got=$(_as_user user1 sh -c 'setsid timeout 30 cat /home/user1/fifo & wait')
check "nothing left behind holds the output root reads" " 1" "$got $((SECONDS - start < 9))"
start=$SECONDS
_test_as user1 -r /home/user1/fifo
check "a test as a user still answers" "0 1" "$? $((SECONDS - start < 2))"
check "in a script it starts too, the input passed on" hi "$(echo hi | bash -c '. /etc/swizzin/sources/globals.sh; _as_user user1 cat')"

exit "$fails"

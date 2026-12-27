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

# outside box update, without its limit: what reads a file is ended, the rest is not
rm -f /home/user1/fifo
_as_user user1 mkfifo /home/user1/fifo
start=$SECONDS
_as_user user1 grep -q x /home/user1/fifo
check "a read of a FIFO ends, outside box update too" 1 "$((SECONDS - start < 9))"
start=$SECONDS
# the user can pause or kill their own processes, not root's limit
(sleep 1 && pkill -STOP -u user1) &
got=$(_as_user user1 cat /home/user1/fifo)
check "even when the user pauses it" " 1" "$got $((SECONDS - start < 13))"
wait
check "the other commands have no limit" 7 "$(_as_user user1 sh -c 'sleep 6; echo 7')"
mkdir -p /opt/app
chown user1: /opt/app
_as_user user1 ln -s /etc/shadow /opt/app/link
check "a link its owner planted is not read as root" "" "$(_read_owned /opt/app/link)"
_as_user user1 mkfifo /opt/app/fifo
start=$SECONDS
check_rc "nor a FIFO waited on" 124 _read_owned /opt/app/fifo
check "for long" 1 "$((SECONDS - start < 9))"
echo kept >/opt/app/file
check "its file is" kept "$(_read_owned /opt/app/file)"
check_rc "a line that is not there" 0 _user_file_lacks user1 '^x' /opt/app/file
check_rc "one that is" 1 _user_file_lacks user1 '^kept' /opt/app/file
check_rc "a file that cannot be read says neither" 1 _user_file_lacks user1 '^x' /opt/app/fifo
check_rc "nor one that is missing" 1 _user_file_lacks user1 '^x' /opt/app/gone
check_rc "no folder" 1 _read_owned /opt/gone/file
rm -rf /opt/app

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
check "a read that never ends is ended" 1 "$((SECONDS - start < 9))"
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

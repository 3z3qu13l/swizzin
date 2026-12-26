#!/bin/bash
# release_swap (sources/functions/releases): the new release in place, or the old one back with its data and venv
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# a unit "app" whose state is a file, as release_swap runs in subshells here
systemctl() {
    case "$*" in
    *is-active*) [[ -f /root/active ]] ;;
    start*) touch /root/active ;;
    stop*) rm -f /root/active ;;
    *) ;;
    esac
}
data=/home/master1/.config/app
# answers when the release in place is not marked broken; a start migrates the data
answers() {
    _as_user master1 sh -c "cat /opt/app/version > $data/app.db"
    cat /opt/.venv/app/packages >/root/ran-with
    [[ ! -f /opt/app/broken ]]
}
# setup <new release's version> [broken]
setup() {
    rm -rf /opt/app /opt/app.* /opt/.venv
    mkdir -p /opt/app /opt/app.new /opt/.venv/app
    echo old >/opt/app/version
    echo "$1" >/opt/app.new/version
    [[ -z $2 ]] || touch /opt/app.new/broken
    echo old >/opt/.venv/app/packages
    _as_user master1 mkdir -p "$data"
    _as_user master1 rm -f "$data"/*
    echo old | _as_user master1 tee "$data/app.db" >/dev/null
    touch /root/active
}
state() {
    # shellcheck disable=SC2012 # plain names
    echo "$(cat /opt/app/version) data:$(cat "$data/app.db") venv:$(cat /opt/.venv/app/packages) $([[ -f /root/active ]] && echo running || echo stopped) left:$(ls -d /opt/app.* /opt/.venv/app.* 2>/dev/null | paste -sd ' ')"
}
swap() { release_swap --venv app App app /opt/app 2 1 "${1:-answers}" master1 "$data" app.db; }

setup new
check_rc "a release that answers" 0 eval '(python3_venv_save app; echo new > /opt/.venv/app/packages; swap; venv_saved=; tmp_exit)'
check "is in place" "new data:new venv:new running left:" "$(state)"
check "with a copy of the data before it" "old" "$(cat "$data/app.db.1.bak")"

setup new broken
check_rc "a release that does not answer" 1 eval '(python3_venv_save app; echo new > /opt/.venv/app/packages; swap)'
check "leaves the old one, its data and its venv" "old data:old venv:old running left:" "$(state)"
check "started again with its own venv" old "$(cat /root/ran-with)"

setup new
rm /root/active
check_rc "an app that was stopped" 0 eval '(swap)'
check "stays stopped" "new data:old venv:old stopped left:" "$(state)"

setup new
check_rc "a script that ends before the swap" 1 eval '(python3_venv_save app; echo new > /opt/.venv/app/packages; exit 1)'
check "puts the venv back" "old venv:old" "$(cat /opt/app/version) venv:$(cat /opt/.venv/app/packages)"

setup new
# a data folder its owner cannot write in
chmod 555 "$data"
check_rc "data that cannot be copied" 1 eval '(python3_venv_save app; swap)'
check "changes nothing" "old venv:old running" "$(cat /opt/app/version) venv:$(cat /opt/.venv/app/packages) $([[ -f /root/active ]] && echo running)"

# --keep: an app whose data is in a folder of its release
unset -f setup state swap
data=/opt/app/data
# setup [broken]
setup() {
    rm -rf /opt/app /opt/app.*
    mkdir -p /opt/app /opt/app.new
    echo old >/opt/app/version
    echo new >/opt/app.new/version
    [[ -z $1 ]] || touch /opt/app.new/broken
    install -d -o master1 -g master1 "$data"
    echo old | _as_user master1 tee "$data/app.db" >/dev/null
    echo cover | _as_user master1 tee "$data/cover" >/dev/null
    touch /root/active
}
state() {
    # shellcheck disable=SC2012 # plain names
    echo "$(cat /opt/app/version) data:$(cat "$data/app.db" "$data/cover" | paste -sd ' ') $([[ -f /root/active ]] && echo running || echo stopped) left:$(ls -d /opt/app.* 2>/dev/null | paste -sd ' ')"
}
swap() { release_swap --keep data App app /opt/app 2 1 answers master1 "$data" app.db; }
# killed <n>: the swap, killed right after its rename number <n>
killed() (
    left=$1
    mv() {
        command mv "$@" || return 1
        ((--left)) || kill -9 "$BASHPID"
    }
    swap
)

setup
check_rc "a release with its data inside, that answers" 0 eval '(swap)'
check "is in place with all of it" "new data:new cover running left:" "$(state)"
check "and a copy of what it may migrate" old "$(cat "$data/app.db.1.bak")"

setup broken
check_rc "one that does not answer" 1 eval '(swap)'
check "leaves the old one with all its data" "old data:old cover running left:" "$(state)"

setup
mkdir /opt/app.new/data
check_rc "a new release with such a folder" 1 eval '(swap)'
check "is refused, never merged" "old data:old cover running left:" "$(state)"

# the old release aside, the new one in its place, the data with it
for n in 1 2 3; do
    setup
    killed "$n" >/dev/null 2>&1
    check_rc "killed after rename $n, it is stopped" 1 test -e /root/active
    check "its data in one place" 1 "$(find /opt -name cover | wc -l)"
    mkdir -p /opt/app.new
    echo new >/opt/app.new/version
    check_rc "a second run after rename $n" 0 eval '(swap)'
    check "ends the upgrade" "new data:new cover running left:" "$(state)"

    setup
    killed "$n" >/dev/null 2>&1
    release_recover /opt/app data
    rm -rf /opt/app.new
    check "after rename $n, the data is back where box remove finds it" "old cover" "$(cat "$data/app.db" "$data/cover" | paste -sd ' ')"
done

setup
mkdir -p /opt/app.old/data
check_rc "data in both folders" 1 eval '(swap)'
check "stays in both" "old data:old cover running left:/opt/app.old" "$(state)"

exit "$fails"

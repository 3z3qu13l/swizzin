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

exit "$fails"

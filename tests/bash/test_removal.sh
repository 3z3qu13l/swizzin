#!/bin/bash
# sources/functions/utils: remove_app, remove_instances and remove_unit delete what they should and keep the rest,
# unit_dropin never goes over the admin's setting
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

systemd=/etc/systemd/system
systemctl() { echo "$*" >>/root/systemctl; }
# there <path>...: those that exist, by their name
there() {
    local p
    for p in "$@"; do [[ ! -e $p ]] || printf '%s ' "${p##*/}"; done
}

# setup: an app with its code, the folder of an interrupted upgrade, its data in the home, its unit and its conf
setup() {
    rm -rf /opt/app* "$systemd"/app* /home/user1/.config/app /etc/nginx/apps/app.conf /root/systemctl
    mkdir -p /opt/app/config /opt/app/bin /opt/app.old "$systemd/app.service.d"
    touch /opt/app/program /etc/nginx/apps/app.conf "$systemd/app.service" "$systemd"/app.service.d/{override,10-swizzin-keys,swizzin-nnp}.conf
    _as_user user1 mkdir -p /home/user1/.config/app
    _as_user user1 touch /home/user1/.config/app/db
    touch /install/.app.lock
}
data=/home/user1/.config/app

setup
APP_PURGE=no remove_app app App "database and settings" "$data" user1 /opt/app >/root/out
check "the data kept" "db" "$(ls "$data")"
check "the rest gone" "" "$(there /opt/app /opt/app.old "$systemd/app.service" /etc/nginx/apps/app.conf /install/.app.lock)"
check "but for the admin's drop-in" "override.conf" "$(ls "$systemd/app.service.d")"
check "it says so" yes "$(grep -q "App's database and settings stay in" /root/out && echo yes)"
check "the unit stopped" yes "$(grep -q '^disable --now -q app$' /root/systemctl && echo yes)"

setup
APP_PURGE=yes remove_app app App "database and settings" "$data" user1 /opt/app >/dev/null
check "the data deleted when asked" "" "$(there "$data" /opt/app /install/.app.lock)"

setup
APP_PURGE=no remove_app app App settings /opt/app/config - /opt/app >/dev/null
check "data inside the code folder stays, alone" "config" "$(ls /opt/app)"
setup
APP_PURGE=yes remove_app app App settings /opt/app/config - /opt/app >/dev/null
check "or goes with it" "" "$(there /opt/app)"
setup
APP_PURGE=no remove_app app App settings /opt/app - >/dev/null
check "an app that is its own data stays whole" "bin config program" "$(find /opt/app -mindepth 1 -printf '%f\n' | sort | paste -sd ' ')"

# a site of the admin's own named after an app that has no port of its own
setup
touch /etc/nginx/sites-enabled/app
APP_PURGE=no remove_app app App settings "$data" user1 /opt/app >/dev/null
check "the admin's site stays" "app " "$(there /etc/nginx/sites-enabled/app)"
swizdb set app/nginx-port 10001
APP_PURGE=no remove_app app App settings "$data" user1 /opt/app >/dev/null
check "the app's own goes, its port kept with its data" "nginx-port " "$(there /etc/nginx/sites-enabled/app "$dbdir/app/nginx-port")"
touch /etc/nginx/sites-enabled/app
APP_PURGE=yes remove_app app App settings "$data" user1 /opt/app >/dev/null
check "its port forgotten with its data" "" "$(there /etc/nginx/sites-enabled/app "$dbdir/app/nginx-port")"

rm -rf "$systemd"/app*
touch "$systemd/app@.service"
mkdir -p "$systemd/app@user1.service.d"
touch "$systemd/app@user1.service.d/swizzin-port.conf"
for u in user1 user2; do
    _as_user "$u" mkdir -p "/home/$u/.config/app"
    _as_user "$u" touch "/home/$u/.config/app/db"
done
: >/root/systemctl
APP_PURGE=no check_rc "the users' data kept" 1 remove_instances app settings "used again" .config/app
check "in each home" "app app " "$(there /home/user1/.config/app /home/user2/.config/app)"
check "the template and the instances' drop-ins gone" "" "$(there "$systemd/app@.service" "$systemd/app@user1.service.d")"
check "each instance stopped" "3" "$(grep -c '^disable --now -q app@' /root/systemctl)"
APP_PURGE=yes check_rc "the users' data deleted" 0 remove_instances app settings "used again" .config/app
check "from each home" "" "$(there /home/user1/.config/app /home/user2/.config/app)"

remove_units=(app-setup.timer app)
touch "$systemd"/app{,-setup}.service "$systemd/app-setup.timer"
APP_PURGE=no remove_app app App settings "$data" user1 >/dev/null
check "the units the script names" "app-setup.service " "$(there "$systemd"/app{,-setup}.service "$systemd/app-setup.timer")"

# dropin <setting>: adds PrivateTmp and prints the drop-in
dropin() {
    rm -f "$systemd/app@.service.d/10-swizzin-tmp.conf"
    unit_dropin app@ tmp "$1" PrivateTmp=yes
    echo "$? $(paste -sd ' ' "$systemd/app@.service.d/10-swizzin-tmp.conf" 2>/dev/null)"
}
rm -rf "$systemd"/app*
check "no unit, no drop-in" "1 " "$(dropin PrivateTmp)"
echo $'[Service]\nExecStart=/bin/true' >"$systemd/app@.service"
check "a unit without the setting gets it" "0 [Service] PrivateTmp=yes" "$(dropin PrivateTmp)"
check_rc "written once" 1 unit_dropin app@ tmp PrivateTmp PrivateTmp=yes
mkdir -p "$systemd/app@user1.service.d"
echo $'[Service]\n PrivateTmp = no' >"$systemd/app@user1.service.d/override.conf"
check "the admin's, on one instance, stays" "1 " "$(dropin PrivateTmp)"
rm "$systemd/app@user1.service.d/override.conf"
echo $'[Service]\nInaccessiblePaths=/srv' >"$systemd/app@.service.d/override.conf"
check "a list without the entry gets it" "0 [Service] PrivateTmp=yes" "$(dropin 'InaccessiblePaths=.*/\.ssh')"
echo 'InaccessiblePaths=-/home/%i/.ssh' >>"$systemd/app@.service.d/override.conf"
check "a list that has it does not" "1 " "$(dropin 'InaccessiblePaths=.*/\.ssh')"

exit "$fails"

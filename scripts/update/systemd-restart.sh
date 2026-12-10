#!/bin/bash
# shellcheck disable=SC2154 # log is exported by globals.sh
# Units installed before December 2026 had no Restart=: a crash, or a dependency down at boot, left the app dead.
# shinkro and jfa-go also started before the network was up, and Bazarr's stop counted as a failure. A drop-in adds
# what the unit file lacks; it goes once the unit is gone, or has it all (a reinstall writes it)

# sorts before systemctl edit's override.conf, in the unit's folder or an instance's (flood@bob.service.d): the admin's
# settings take precedence
dropin=10-swizzin-restart.conf
changed=

# unit_dropin <unit> <Key=Value>...: writes /etc/systemd/system/<unit>.d/10-swizzin-restart.conf with the settings neither
# the unit nor its other drop-ins have (After= and Wants= in [Unit], the rest in [Service]); deletes it when none is
# missing or the unit is gone. Sets changed when it wrote or deleted it
unit_dropin() {
    local dir=/etc/systemd/system/$1.d files=() f kv key unitpart="" servicepart="" content=""
    [[ -f /etc/systemd/system/$1 ]] && files+=("/etc/systemd/system/$1")
    shift
    if ((${#files[@]})); then
        for f in "$dir"/*.conf; do
            [[ -f $f && $f != "$dir/$dropin" ]] && files+=("$f")
        done
        for kv in "$@"; do
            key=${kv%%=*}
            case $key in
                After | Wants | SuccessExitStatus) grep -Eqs "^${key}=(.*[[:space:]])?${kv#*=}([[:space:]]|$)" "${files[@]}" && continue ;;
                *) grep -qs "^${key}=" "${files[@]}" && continue ;;
            esac
            if [[ $key == After || $key == Wants ]]; then
                unitpart+="$kv"$'\n'
            else
                servicepart+="$kv"$'\n'
            fi
        done
        [[ -n $unitpart ]] && content+="[Unit]"$'\n'"$unitpart"
        [[ -n $servicepart ]] && content+="[Service]"$'\n'"$servicepart"
    fi
    if [[ -z $content ]]; then
        [[ -f $dir/$dropin ]] || return 0
        rm -f "$dir/$dropin"
        rmdir "$dir" 2> /dev/null
    else
        [[ $(cat "$dir/$dropin" 2> /dev/null) == "${content%$'\n'}" ]] && return 0
        mkdir -p "$dir"
        printf '%s' "$content" > "$dir/$dropin"
    fi
    changed=1
}

onfailure=(Restart=on-failure RestartSec=10)
for unit in autobrr@ netronome@ qui@ flood@ transmission@ qbittorrent@ calibrecs calibreweb sickgear; do
    unit_dropin "$unit.service" "${onfailure[@]}"
done
for unit in shinkro@ jfago; do
    unit_dropin "$unit.service" Wants=network-online.target After=network-online.target "${onfailure[@]}"
done
# with no main PID (GuessMainPID=no), systemd sees their crash as a clean exit, which on-failure ignores
for unit in medusa sickchill tautulli; do
    unit_dropin "$unit.service" Restart=always RestartSec=10
done
# Bazarr exits -100 (EXIT_INTERRUPT) when stopped
unit_dropin bazarr.service SuccessExitStatus=156

[[ -n $changed ]] || exit 0
echo_progress_start "Updating app services to restart after a crash"
systemctl daemon-reload
echo_progress_done

#!/bin/bash
# sources/functions/plex: root sets Plex's settings as plex, in a folder that account controls

# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/plex
. /etc/swizzin/sources/functions/plex

id plex >/dev/null 2>&1 || useradd --system plex
install -d -o plex -g plex "/home/plexdir" "/home/plexdir/Plex Media Server"
plex_prefs="/home/plexdir/Plex Media Server/Preferences.xml"
write() { rm -f "$plex_prefs" && printf '%s\n' '<?xml version="1.0"?>' "$1" >"$plex_prefs" && chown plex:plex "$plex_prefs" && chmod 600 "$plex_prefs"; }

write '<Preferences A="1" MyToken="keep" B=""/>'
setPref Token 'x\1&"y'
check "a missing setting is added, any character as it is" '<Preferences Token="x\1&"y" A="1" MyToken="keep" B=""/>' "$(tail -n 1 "$plex_prefs")"
write '<Preferences A="1" MyToken="keep" B=""/>'
setPref B 2
setPref A 3
check "a setting there is replaced, first, last or empty" '<Preferences A="3" MyToken="keep" B="2"/>' "$(tail -n 1 "$plex_prefs")"
check "read back" "3 keep" "$(getPref A) $(getPref MyToken)"
check "the file stays plex's, closed" "plex 600" "$(stat -c '%U %a' "$plex_prefs")"
# what Plex answers about itself: running, or empty when it is stopped
running='' identity=''
unit_has_port() { [[ -n $running ]]; }
systemctl() { echo "PLEX_HOME=/usr/lib \"PLEX_DIR=${settings_dir}\""; }
settings_dir=${plex_prefs%/Plex Media Server/*}
curl() { printf '<MediaContainer claimed="%s"/>\n' "$identity"; }
write '<Preferences PlexOnlineToken="abc"/>'
check_rc "a Plex with an account" 1 plex_unclaimed
write '<Preferences A="1"/>'
check_rc "stopped, its settings name no account" 0 plex_unclaimed
running=1 identity=0
check_rc "it says so itself" 0 plex_unclaimed
running='' settings_dir=/mnt/disk
check_rc "stopped, its unit keeps its settings elsewhere: not sure" 1 plex_unclaimed
running=1 settings_dir=${plex_prefs%/Plex Media Server/*} identity=1
check_rc "claimed, its settings in another folder than these" 1 plex_unclaimed
running='' identity=''
rm -f "$plex_prefs"
check_rc "stopped, no settings where they should be: not sure" 1 plex_unclaimed

write '<Other A="1"/>'
check_rc "a file that is not Plex's settings" 1 setPref Z 2

rm -f "$plex_prefs"
echo '<Preferences A="1"/>' >/opt/system-file
ln -s /opt/system-file "$plex_prefs"
setPref A 2
check "a file of the system behind a link planted there is not written" '<Preferences A="1"/>' "$(cat /opt/system-file)"

exit "$fails"

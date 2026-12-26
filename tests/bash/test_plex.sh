#!/bin/bash
# sources/functions/plex: root sets Plex's settings as plex, in a folder that account controls

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/plex
. /etc/swizzin/sources/functions/plex

id plex >/dev/null 2>&1 || useradd --system plex
install -d -o plex -g plex /home/plexdir
plex_prefs="/home/plexdir/Preferences.xml"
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
write '<Other A="1"/>'
check_rc "a file that is not Plex's settings" 1 setPref Z 2

rm -f "$plex_prefs"
echo '<Preferences A="1"/>' >/opt/system-file
ln -s /opt/system-file "$plex_prefs"
setPref A 2
check "a file of the system behind a link planted there is not written" '<Preferences A="1"/>' "$(cat /opt/system-file)"

exit "$fails"

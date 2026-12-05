#!/bin/bash
# Removes the curl and c-ares that older installs built into /usr/local (rTorrent, box upgrade curl).
# No lock check: box upgrade curl built them without rTorrent, and curl_local_remove only acts on those builds.
#shellcheck source=sources/functions/curl
. /etc/swizzin/sources/functions/curl
curl_local_remove

#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_app lounge "The Lounge" "accounts, networks, settings and chat logs" /opt/lounge - /opt/thelounge
# the account that owns the kept data stays with it
[[ -d /opt/lounge ]] || deluser lounge >> /dev/null 2>&1
rm -f /usr/local/bin/thelounge
# an install made before /opt/thelounge, with yarn global
if command -v yarn > /dev/null; then
    yarn --non-interactive global remove thelounge >> /dev/null 2>&1
    yarn --non-interactive cache clean >> /dev/null 2>&1
fi

#!/bin/bash
# Node update check
# author: liara
#shellcheck source=sources/functions/npm
. /etc/swizzin/sources/functions/npm
# servers set up before NodeSource's repository was limited to nodejs: it could replace any distribution package
if [[ -f /etc/apt/sources.list.d/nodesource.list ]]; then
    apt_pin_origin nodesource deb.nodesource.com nodejs
fi
npm_update

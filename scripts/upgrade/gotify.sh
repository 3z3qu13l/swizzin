#!/bin/bash
# Gotify upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/gotify
. /etc/swizzin/sources/functions/gotify

upgrade_release gotify Gotify gotify/server "$gotify_opt"

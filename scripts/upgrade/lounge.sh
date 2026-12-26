#!/usr/bin/env bash
# The Lounge upgrader: the new release stays only once it answers, otherwise the old one comes back with config.js and
# the users' files

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/lounge
. /etc/swizzin/sources/functions/lounge

lounge_from_yarn_global
upgrade_release lounge "The Lounge" thelounge/thelounge "$lounge_dir"

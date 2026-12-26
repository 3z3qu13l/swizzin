#!/bin/bash
# Komga upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga

komga_dependencies
upgrade_release komga Komga gotson/komga "$komga_dir"
# an install that could not claim Komga left it closed: retried here, also when up to date
komga_claim || true

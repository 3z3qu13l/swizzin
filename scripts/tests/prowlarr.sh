#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_test prowlarr

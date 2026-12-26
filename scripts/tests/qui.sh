#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

peruser_test qui api/auth/me

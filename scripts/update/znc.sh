#!/bin/bash

if [[ -f /install/.znc.lock ]]; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    # it warns itself: a certificate it cannot install must not stop box update
    le_znc_hook || true
fi

#!/bin/bash
# acme.sh, moved to the version swizzin pins where it renews a certificate of box install letsencrypt
if grep -qsE "^Le_RealKeyPath='?/etc/nginx/ssl/" /root/.acme.sh/*/*.conf; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    le_acme_update
fi

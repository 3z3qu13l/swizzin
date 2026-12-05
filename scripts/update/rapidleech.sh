#!/bin/bash
# Rapidleech is archived upstream since 2021 and no longer installed: servers that have it are told once per update

if [[ -f /install/.rapidleech.lock ]]; then
    echo_warn "Rapidleech is archived upstream since 2021 and no longer fixed: remove it with box remove rapidleech"
fi

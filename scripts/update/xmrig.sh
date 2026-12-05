#!/bin/bash
# KillMode=none is deprecated: systemd now stops whatever xmrig leaves behind in its unit

unit=/etc/systemd/system/xmrig.service
if [[ -f $unit ]] && grep -q '^KillMode=none$' "$unit"; then
    sed -i '/^KillMode=none$/d' "$unit"
    systemctl daemon-reload
fi

if [[ -f /install/.xmrig.lock ]]; then
    echo_warn "swizzin no longer installs xmrig, a cryptocurrency miner: remove it with box remove xmrig"
fi

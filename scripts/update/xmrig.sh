#!/bin/bash
# KillMode=none is deprecated: systemd now stops whatever xmrig leaves behind in its unit

unit=/etc/systemd/system/xmrig.service
if [[ -f $unit ]] && grep -q '^KillMode=none$' "$unit"; then
    sed -i '/^KillMode=none$/d' "$unit"
    systemctl daemon-reload
fi

# installs without a wallet mined for the swizzin pool, and every build sent xmrig's donation there
if [[ -f /install/.xmrig.lock ]] && grep -qs diglett.swizzin.ltd /home/*/.xmrig/config.json /usr/local/bin/xmrig; then
    echo_warn "xmrig still mines or donates to diglett.swizzin.ltd. To mine for your own wallet: box remove xmrig, then box install xmrig"
fi

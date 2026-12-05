#!/bin/bash
# The 2020 move to sickgear.service deleted sickchill@.service instead of sickgear@.service: the template is left
# beside the new unit. Removed only since 2026-11, so kept until 2028-11 (the two-year rule of CONTRIBUTING)
if [[ -f /install/.sickgear.lock && -f /etc/systemd/system/sickgear.service && -f /etc/systemd/system/sickgear@.service ]]; then
    systemctl disable -q "sickgear@$(_get_master_username)" > /dev/null 2>&1
    rm -f /etc/systemd/system/sickgear@.service
    systemctl daemon-reload
fi

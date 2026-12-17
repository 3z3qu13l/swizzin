#!/bin/bash
# rTorrent's and FileBrowser Quantum's units written before NoNewPrivileges: a drop-in adds it, applied at their next
# start (no restart here, it would stop the downloads). The other apps' units get it at install only. Never over a
# NoNewPrivileges= the admin set, in the unit or any drop-in of it or of an instance
reload=
for unit in rtorrent@ filebrowserquantum; do
    [[ -f /install/.${unit%@}.lock && -f /etc/systemd/system/${unit}.service ]] || continue
    dropin=/etc/systemd/system/${unit}.service.d/swizzin-nnp.conf
    grep -qs '^\s*NoNewPrivileges\s*=' "/etc/systemd/system/${unit}.service" /etc/systemd/system/"${unit}"*.service.d/*.conf && continue
    mkdir -p "${dropin%/*}"
    printf '%s\n' '[Service]' 'NoNewPrivileges=yes' > "$dropin"
    reload=1
done
[[ -z $reload ]] || systemctl daemon-reload

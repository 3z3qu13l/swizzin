#!/bin/bash
#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

systemctl disable -q --now ombi
if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/ombi.conf
    systemctl reload nginx
fi

rm -f /etc/apt/sources.list.d/ombi.list /usr/share/keyrings/ombi-archive-keyring.gpg
rm -f /etc/apt/preferences.d/ombi

# installed from its GitHub release (Debian 13 and later), not from apt
github=
ombi_from_apt || github=1

# its users, requests and settings stay unless the master asks; OMBI_PURGE=yes answers without a question
if [[ $OMBI_PURGE == yes ]] || { [[ -z $OMBI_PURGE ]] && ask "Delete Ombi's users, requests and settings in /etc/Ombi?" N; }; then
    [[ -z $github ]] && apt_remove ombi --purge
    if [[ -d /opt/ombi ]]; then
        rm -rf /opt/ombi
        rm -rf /etc/ombi
    fi

    if [[ -d /opt/Ombi ]]; then
        rm -rf /opt/Ombi
        rm -rf /etc/Ombi
    fi
else
    if [[ -n $github ]]; then
        rm -rf /opt/Ombi
    else
        apt_remove ombi
    fi
fi

rm -f /usr/local/lib/systemd/system/ombi.service
rm -f /etc/systemd/system/ombi.service.d/override.conf
rmdir --ignore-fail-on-non-empty /etc/systemd/system/ombi.service.d 2> /dev/null
systemctl daemon-reload

swizdb clear ombi/admin
rm /install/.ombi.lock

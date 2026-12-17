#!/bin/bash
# Ensures that dependencies are installed and corrects them if that is not the case.

if ! which add-apt-repository > /dev/null && [ "$(_os_codename)" != "trixie" ]; then
    apt_install software-properties-common # Ubuntu may require universe/mutliverse enabled for certain packages so we must ensure repos are enabled before deps are attempted to installed
fi

# _add_components file component...: adds the missing components to every Components line of a deb822 sources
# file, and asks for an apt update when it changed it
_add_components() {
    local listFile=$1 tmpFile component
    shift
    # next to the list: mv then renames on the same disk, where /tmp may be a tmpfs. apt skips .save files silently
    tmpFile=$(mktemp --suffix=.save "${listFile}.XXXXXX") || return 1
    cp "$listFile" "$tmpFile"
    for component in "$@"; do
        # whole words: non-free-firmware is not non-free
        sed -i -E "/^Components:/ {
            /[[:space:]]$component([[:space:]]|\$)/! s/\$/ $component/
        }" "$tmpFile"
    done

    if ! cmp -s "$listFile" "$tmpFile"; then
        trigger_apt_update=true
        # the file's own mode, not mktemp's 600; mv: a full disk cannot leave it empty
        chmod --reference="$listFile" "$tmpFile" && mv "$tmpFile" "$listFile"
    fi
    rm -f "$tmpFile"
}

if [[ $(_os_distro) == "ubuntu" ]]; then
    listFile="/etc/apt/sources.list.d/ubuntu.sources"
    if [[ -f ${listFile} ]]; then
        _add_components "$listFile" universe multiverse restricted
    else
        if ! grep 'universe' /etc/apt/sources.list | grep -q -v '^#'; then
            echo_info "Enabling universe repo"
            # shellcheck disable=SC2154 # log is exported by globals.sh
            add-apt-repository -y universe >> ${log} 2>&1
            trigger_apt_update=true
        fi
        if ! grep 'multiverse' /etc/apt/sources.list | grep -q -v '^#'; then
            echo_info "Enabling multiverse repo"
            add-apt-repository -y multiverse >> ${log} 2>&1
            trigger_apt_update=true
        fi
        if ! grep 'restricted' /etc/apt/sources.list | grep -q -v '^#'; then
            echo_info "Enabling restricted repo"
            add-apt-repository -y restricted >> ${log} 2>&1
            trigger_apt_update=true
        fi
    fi
elif [[ $(_os_distro) == "debian" ]]; then
    listFile="/etc/apt/sources.list.d/debian.sources"
    if [[ -f ${listFile} ]]; then
        _add_components "$listFile" contrib non-free
    else
        if ! grep -P '\bcontrib(\s|$)' /etc/apt/sources.list | grep -q -v '^#'; then
            echo_info "Enabling contrib repo"
            if [[ $(_os_codename) != "trixie" ]]; then
                apt-add-repository -y contrib >> ${log} 2>&1
            else
                sed -i '/debian\.org/ s/^\(deb .*main\)/\1 contrib/' /etc/apt/sources.list >> ${log} 2>&1
            fi
            trigger_apt_update=true
        fi
        if ! grep -P '\bnon-free(\s|$)' /etc/apt/sources.list | grep -q -v '^#'; then
            echo_info "Enabling non-free repo"
            if [[ $(_os_codename) != "trixie" ]]; then
                apt-add-repository -y non-free >> ${log} 2>&1
            else
                sed -i '/debian\.org/ s/^\(deb .*main.*\)/\1 non-free/' /etc/apt/sources.list >> ${log} 2>&1
            fi
            trigger_apt_update=true
        fi
    fi
fi
if [[ $trigger_apt_update == "true" ]]; then
    apt_update
fi

#space-separated list of required GLOBAL SWIZZIN dependencies (NOT application specific ones)
dependencies="whiptail git sudo curl wget lsof rsyslog fail2ban apache2-utils openssl acl vnstat build-essential jq python3 net-tools gnupg2 cracklib-runtime unzip ccze cron logrotate"

apt_install "${dependencies[@]}"

# box writes to /root/logs at every command, and each box test leaves a file there
install -m 644 /etc/swizzin/sources/logrotate.conf /etc/logrotate.d/swizzin

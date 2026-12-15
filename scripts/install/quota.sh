#!/bin/bash
#
# [Quick Box :: Install User Quotas]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | JMSolo
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2016
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

green=$(tput setaf 2)
yellow=$(tput setaf 3)
bold=$(tput bold)
normal=$(tput sgr0)

#shellcheck source=sources/functions/quota
. /etc/swizzin/sources/functions/quota

[[ -z $QUOTA_MOUNT ]] && _no_terminal && QUOTA_MOUNT=root
if [[ -z $QUOTA_MOUNT ]]; then
    echo
    echo "##################################################################################"
    echo "#${bold} By default the quota script will use ${green}/${normal} ${bold}as the${normal}"
    echo "#${bold} primary partition for mounting quotas.${normal}"
    echo "#"
    echo "#${bold} Some providers, such as OVH and SYS force ${green}/home${normal} ${bold}as the primary mount ${normal}"
    echo "#${bold} on their server setups. So if you have an OVH or SYS server and have not"
    echo "#${bold} modified your partitions, it is safe to choose option ${yellow}2)${normal} ${bold}below.${normal}"
    echo "#"
    echo "#${bold} If you are not sure:${normal}"
    echo "#${bold} I have listed out your current partitions below. Your mountpoint will be"
    echo "#${bold} listed as ${green}/home${normal} ${bold}or ${green}/${normal}${bold}. ${normal}"
    echo "#"
    echo "#${bold} Typically, the partition with the most space assigned is your default.${normal}"
    echo "##################################################################################"
    echo
    lsblk
    echo
    echo -e "${bold}${yellow}1)${normal} / - ${green}root mount${normal}"
    echo -e "${bold}${yellow}2)${normal} /home - ${green}home mount${normal}"
    echo -ne "${bold}${yellow}What is your mount point for user quotas?${normal} (Default ${green}1${normal}): "
    read version
    case $version in
        2) QUOTA_MOUNT=home ;;
        *) QUOTA_MOUNT=root ;;
    esac
fi
case $QUOTA_MOUNT in
    root) mnt=/ ;;
    home) mnt=/home ;;
    *)
        echo_error "QUOTA_MOUNT must be root or home"
        exit 1
        ;;
esac
echo "Using ${green}$QUOTA_MOUNT mount${normal} for quotas"
echo

function _installquota() {
    local line opts hook edited kver flavour image_abi extra_abi
    # the mount point's own line only: not a comment, nor another line that merely contains "$mnt "
    line=$(awk -v m="$mnt" '$1 !~ /^#/ && $2 == m { print NR }' /etc/fstab)
    if [[ ! $line =~ ^[0-9]+$ ]]; then
        echo_error "Cannot find a single line for $mnt in /etc/fstab. Installer cannot continue."
        exit 1
    fi
    opts=",$(awk -v n="$line" 'NR == n { print $4 }' /etc/fstab),"
    if [[ $opts == *,defaults,* ]]; then
        hook=defaults
    elif [[ $opts == *,errors=remount-ro,* ]]; then
        hook=errors=remount-ro
    else
        echo_error "Could not find a hook in /etc/fstab for quotas to install to. Quota requires either defaults or errors=remount-ro to be present as a mount option for the intended quota partition."
        exit 1
    fi

    check_installed quota || quota_added=1
    apt_install quota
    # the kernel's quota format. Ubuntu may ship it in the running kernel's extra modules; not linux-image-extra-virtual,
    # which pulls in the generic kernel on a cloud kernel (aws, azure, gcp...)
    kver=$(uname -r)
    if ! modinfo quota_v2 > /dev/null 2>&1 && apt-cache show "linux-modules-extra-$kver" > /dev/null 2>&1; then
        apt_install "linux-modules-extra-$kver"
        # the next kernels need theirs too: the flavour's metapackage (aws, azure, gcp), only when it follows the same
        # kernel as the installed linux-image-<flavour>; one that lags behind (Azure on 24.04) would add another kernel
        flavour=${kver#*-*-}
        image_abi=$(apt-cache depends "linux-image-$flavour" 2> /dev/null | sed -n "s/^ *Depends: linux-image-\([0-9].*-$flavour\)$/\1/p" | head -n 1)
        extra_abi=$(apt-cache depends "linux-modules-extra-$flavour" 2> /dev/null | sed -n "s/^ *Depends: linux-modules-extra-\([0-9].*-$flavour\)$/\1/p" | head -n 1)
        if check_installed "linux-image-$flavour" && [[ -n $image_abi && $image_abi == "$extra_abi" ]]; then
            apt_install "linux-modules-extra-$flavour"
        else
            echo_warn "After each kernel upgrade, install that kernel's linux-modules-extra package before rebooting, or user quotas stay off"
        fi
    fi
    if ! modinfo quota_v2 > /dev/null 2>&1; then
        [[ -n $quota_added ]] && apt_remove quota
        echo_error "The running kernel ($kver) has no quota_v2 module, which user quotas need: /etc/fstab was not changed. If a newer kernel is installed (the archive may no longer have this one's linux-modules-extra), reboot into it, then run box install quota again"
        exit 1
    fi

    # already there when an earlier install stopped after this step
    if [[ $opts != *,usrjquota=* ]]; then
        sed -i -e "${line}s/\([[:space:],]\)${hook}\([[:space:],]\|$\)/\1${hook},usrjquota=aquota.user,jqfmt=vfsv1\2/" /etc/fstab
        edited=1
        systemctl daemon-reload
    fi
    # a line the kernel refuses would stop the next boot
    if ! mount -o remount "$mnt" >> "${log}" 2>&1; then
        [[ -n $edited ]] && quota_fstab_strip "$line"
        [[ -n $quota_added ]] && apt_remove quota
        echo_error "$mnt could not be remounted with quotas (an ext4 file system is needed): /etc/fstab is back as it was"
        exit 1
    fi
    quotacheck -uMF vfsv1 "$mnt" >> "${log}" 2>&1
    quotaon -uv "$mnt" >> "${log}" 2>&1
    systemctl start quota >> "${log}" 2>&1
    quota_on "$mnt" || echo_warn "User quotas are not on for $mnt, see $log"

    if [[ -d /srv/rutorrent ]]; then
        #shellcheck source=sources/functions/rutorrent
        . /etc/swizzin/sources/functions/rutorrent
        rutorrent_fix_quota
    fi
}

_installquota

quota_sudoers || exit 1

echo "${QUOTA_MOUNT}" > /install/.quota.lock

echo_success "Quotas installed"
echo_info "Use the command setdisk to set quotas per user. box adduser sets a new user's quota from QUOTA_SIZE (500GB, 2TB or max), asks it at a terminal, and sets none without one"

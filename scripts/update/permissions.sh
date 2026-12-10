#!/bin/bash

# Only swizzin's users: another account's home (an admin's 700) is not ours to open to its group.
# A root-owned home is an SFTP chroot, left as it is
for u in $(_get_user_list); do
    if [[ -d /home/$u && ! -L /home/$u && $(stat -c %U "/home/$u") == "$u" ]]; then chmod 750 "/home/$u"; fi
done
master=$(cut -d: -f1 < /root/.master.info)

# Ensure .config dir is correctly owned
if [[ -d /home/${master}/.config && ! -L /home/${master}/.config ]]; then
    # TODO do for all users maybe?
    perm=$(stat -c '%U' /home/"${master}"/.config)
    if [[ ! $perm == ${master} ]]; then
        echo_progress_start "Fixing ownership of master's .config dir"
        # not chown -R: the master can swap a folder of it for a link while root walks it. find enters each folder
        # without following links, and chown -h changes the entry it is given, from inside that folder
        find /home/"${master}"/.config -xdev ! -user "${master}" -execdir chown -h "${master}": {} +
        echo_progress_done
    fi
fi

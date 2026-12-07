#!/bin/bash
# box install x2go on Debian left /tmp at mode 755 (apt_key_install reset the folder of its temporary keyring),
# then failed before writing its lock: only root could write in /tmp, and apt failed to check its sources'
# signatures. First of the update scripts, since the others may need apt. A root-owned /tmp at exactly 755 has
# no legitimate use, so the check is on that state, not on x2go.

[[ -d /tmp && ! -L /tmp && $(stat -c %a /tmp) == 755 && $(stat -c %U /tmp) == root ]] || exit 0

echo_progress_start "Giving /tmp back its sticky, world-writable mode"
chmod 1777 /tmp
echo_progress_done

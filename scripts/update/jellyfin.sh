#!/usr/bin/env bash
#
# The install finishes the first-run wizard only when the server answers: a server stopped or too slow then keeps
# it open to whoever reaches it first. Retried at each update (it tells the admin so), not a migration
if [[ -f /install/.jellyfin.lock ]] && systemctl -q is-active jellyfin &&
    ! grep -q '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /etc/jellyfin/system.xml 2> /dev/null; then
    #shellcheck source=sources/functions/jellyfin
    . /etc/swizzin/sources/functions/jellyfin
    echo_progress_start "Finishing Jellyfin's first-run wizard"
    if jellyfin_finish_wizard; then echo_progress_done; else echo_progress_done "Not finished"; fi
fi

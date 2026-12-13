#!/bin/bash

# The install finishes the first-run wizard only when the server answers: a server stopped or too slow then keeps
# it open to whoever reaches it first. Retried at each update, not a migration
if [[ -f /install/.emby.lock ]] && ! grep -q '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /var/lib/emby/config/system.xml 2> /dev/null &&
    systemctl -q is-active emby-server; then
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    #shellcheck source=sources/functions/emby
    . /etc/swizzin/sources/functions/emby
    echo_progress_start "Finishing Emby's first-run wizard"
    if emby_finish_wizard; then echo_progress_done; else echo_progress_done "Not finished"; fi
fi

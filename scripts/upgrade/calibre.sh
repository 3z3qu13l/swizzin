#!/usr/bin/env bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre

# no-rollback: calibre_run_installer runs the new release before it takes the place of the old one, which it puts back when a
# step fails
# the way it was installed: the distribution's package and calibre's own release never replace each other
if [[ ! -d /opt/calibre ]]; then
    apt_install --only-upgrade calibre
elif ! calibre_archive_runs; then
    echo_warn "calibre's latest release does not run on this server (it needs glibc ${calibre_glibc}): the installed one stays"
    exit 0
elif release_up_to_date Calibre kovidgoyal/calibre "$(cat /opt/calibre/.swizzin-version 2> /dev/null)" /opt/calibre; then
    exit 0
elif ! calibre_run_installer; then
    echo_error "failed to upgrade calibre"
    exit 1
fi
# the content server runs calibre's code: it would keep the old one until its next restart
systemctl try-restart calibrecs >> "$log" 2>&1
echo_success "Calibre upgraded"

#!/bin/bash
# jfa-go installed before the fix of #171: behind nginx it answered on every address, its setup page included, which
# asks no login. The nginx script now keeps it on 127.0.0.1

[[ -f /install/.jfago.lock ]] || exit 0
#shellcheck source=sources/functions/jfago
. /etc/swizzin/sources/functions/jfago

if [[ -f /install/.nginx.lock && ! -f $jfago_nginx_dropin ]]; then
    echo_progress_start "Restricting jfa-go to nginx (127.0.0.1)"
    bash /usr/local/bin/swizzin/nginx/jfago.sh || echo_warn "Could not restrict jfa-go to 127.0.0.1 (see $log)"
    # update/nginx.sh only reloads for the confs that change during its own run
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done
fi

# The old install wrote url_base before the setup: jfa-go then skipped its setup page (no first_run line), or the
# page sent its requests under /jfa-go/, where they find nothing (first_run = true)
if [[ -f $jfago_config ]] && ! grep -qE '^first_run\s*=\s*false' "$jfago_config" &&
    sed -n '/^\[ui\]/,/^\[/p' "$jfago_config" | grep -qE '^url_base\s*=\s*\S'; then
    echo_warn "jfa-go's setup could not be finished with the old install: run box remove jfago, then box install jfago"
fi
exit 0

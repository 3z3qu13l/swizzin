#!/bin/bash
# autobrr installed without nginx used to keep the base URL /autobrr/, which only works behind a proxy that strips it:
# its page could not load on its own port. It goes to the root of that port, as a new install without nginx does
[[ -f /install/.autobrr.lock && ! -f /install/.nginx.lock ]] || exit 0

for user in $(_get_user_list); do
    conf=/home/${user}/.config/autobrr/config.toml
    _as_user "$user" grep -qsx 'host = "0.0.0.0"' "$conf" && _as_user "$user" grep -qsx 'baseUrl = "/autobrr/"' "$conf" || continue
    if _rewrite_file "$user" "$conf" sed 's|^baseUrl = "/autobrr/"$|baseUrl = "/"|'; then
        systemctl try-restart "autobrr@${user}"
    else
        echo_warn "Could not move autobrr of ${user} to the root of its port, its page may not load (see $log)"
    fi
done
exit 0

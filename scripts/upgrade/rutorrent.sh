#!/bin/bash
# ruTorrent upgrader: the latest release of the same major version, from ruTorrent's own git clone, then its
# nginx config written again

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent

if [[ -d /srv/rutorrent ]] && [[ ! -f /install/.rutorrent.lock ]]; then
    touch /install/.rutorrent.lock
fi

if [[ ! -f /install/.rutorrent.lock ]]; then
    echo_error "ruTorrent doesn't appear to be installed. Script exiting."
    exit 1
fi

# What swizzin changes in the release, kept across the checkout: the plugins removed (by the install or
# box rtx) stay removed, conf/config.php (which an admin may have edited) is put back, the plugin settings
# written again. Then the new files become root's like the rest of the code
function _rutorrent_after_checkout() {
    local p
    for p in "${removed[@]}"; do rm -rf "/srv/rutorrent/$p"; done
    cat "$config" > /srv/rutorrent/conf/config.php
    rutorrent_plugin_confs
    if [[ -f /install/.quota.lock ]]; then rutorrent_fix_quota; fi
    rutorrent_perms
}

# Moves ruTorrent's clone to tag $1, or back to the commit it was on if that fails
function _rutorrent_upgrade_to() {
    local tag=$1 old p
    old=$(rutorrent_git rev-parse HEAD) || return 1
    config=$(mktemp) || return 1
    cp /srv/rutorrent/conf/config.php "$config" || return 1
    removed=()
    while IFS= read -r p; do
        [[ -d /srv/rutorrent/$p ]] || removed+=("$p")
    done < <(rutorrent_git ls-tree -d --name-only HEAD plugins/)

    echo_progress_start "Upgrading ruTorrent to ${tag}"
    # no credential prompt if the repository went private, and no endless wait on a stalled download
    if ! GIT_TERMINAL_PROMPT=0 rutorrent_git -c core.fsmonitor= -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 \
        fetch -q --depth 1 origin "refs/tags/${tag}:refs/tags/${tag}" >> "$log" 2>&1; then
        rm -f "$config"
        echo_warn "Could not download ruTorrent ${tag}, it stays as it is"
        return 1
    fi
    if ! rutorrent_git -c core.fsmonitor= checkout -q -f "refs/tags/${tag}" >> "$log" 2>&1; then
        rutorrent_git -c core.fsmonitor= checkout -q -f "$old" >> "$log" 2>&1
        _rutorrent_after_checkout
        rm -f "$config"
        echo_warn "Could not switch ruTorrent to ${tag} (see $log), it stays as it was"
        return 1
    fi
    _rutorrent_after_checkout
    rm -f "$config"
    echo_progress_done "ruTorrent ${tag} installed"
}

# root git only reads ruTorrent's clone once it is root's
if rutorrent_perms_needed; then rutorrent_perms; fi
current=$(rutorrent_git describe --tags --abbrev=0 2> /dev/null)
latest=$(github_latest_version Novik/ruTorrent)
if [[ -z $current ]]; then
    echo_warn "ruTorrent's version could not be read: run box update, then box upgrade rutorrent again"
elif [[ -z $latest ]]; then
    echo_warn "Could not find the latest ruTorrent release, it stays at ${current}"
elif dpkg --compare-versions "${latest#v}" le "${current#v}"; then
    echo_info "ruTorrent ${current} is up to date"
elif current_major=${current#v} latest_major=${latest#v} && [[ ${current_major%%.*} != "${latest_major%%.*}" ]]; then
    echo_warn "ruTorrent ${latest} is a new major version: its plugins may not work with ${current}'s. Reinstall ruTorrent to get it"
else
    _rutorrent_upgrade_to "$latest"
fi

bash /usr/local/bin/swizzin/nginx/rutorrent.sh
systemctl reload nginx

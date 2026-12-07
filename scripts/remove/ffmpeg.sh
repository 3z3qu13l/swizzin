#!/bin/bash
# ffmpeg remover, only while no app needs it. box runs it only with /install/.ffmpeg.lock:
# without it, the ffmpeg may be the admin's own (apt_install marks it as manually installed)

# Dispatcharr and Superstation install ffmpeg without the lock, ruTorrent and Navidrome create it
needed=()
for app in rutorrent:ruTorrent navidrome:Navidrome dispatcharr:Dispatcharr superstation:Superstation bazarr:Bazarr; do
    [[ -f /install/.${app%%:*}.lock ]] && needed+=("${app#*:}")
done
if ((${#needed[@]})); then
    echo_error "ffmpeg stays, these apps need it: ${needed[*]}"
    exit 1
fi

# apt would remove every package that depends on ffmpeg with it
others=$(apt-get -s remove ffmpeg 2>> "$log" | awk '$1 == "Remv" && $2 != "ffmpeg" { print $2 }')
if [[ -n $others ]]; then
    echo_error "ffmpeg stays, removing it would also remove: ${others//$'\n'/ }"
    exit 1
fi

[[ -f /install/.sportarr.lock ]] && echo_warn "Sportarr can no longer read media files or record without ffmpeg"
[[ -f /install/.medusa.lock ]] && echo_warn "Medusa's stream check, if turned on, no longer works without ffmpeg"

apt_remove ffmpeg
rm -f /install/.ffmpeg.lock

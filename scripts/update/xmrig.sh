#!/bin/bash
if [[ -f /install/.xmrig.lock ]]; then
    echo_warn "swizzin no longer installs xmrig, a cryptocurrency miner: remove it with box remove xmrig"
fi

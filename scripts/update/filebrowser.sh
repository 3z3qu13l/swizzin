#!/bin/bash
# File Browser is archived upstream since 2026 and no longer installed: servers that have it are told once per update

if [[ -f /install/.filebrowser.lock ]]; then
    echo_warn "File Browser is archived upstream and gets no security fixes: move to FileBrowser Quantum with box remove filebrowser, then box install filebrowserquantum"
fi

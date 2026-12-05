#!/bin/bash

if [[ -f /install/.mango.lock ]]; then
    echo_warn "Mango is no longer supported. Please uninstall it using 'box remove mango'"
fi

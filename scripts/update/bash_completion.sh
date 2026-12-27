#!/bin/bash
# The completion of the box command, in root's shells

if [[ ! -e /etc/bash_completion.d/box ]]; then
    ln -s '/etc/swizzin/sources/bash_completion' '/etc/bash_completion.d/box'
    echo_info "Shell completions for the box command have been installed. They will be applied the next time you log into a bash shell"
fi
# the two lists it read until 2026-12-27
rm -rf "$(swizdb path bash_completion)"

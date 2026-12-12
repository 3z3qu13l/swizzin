#!/bin/bash
[[ -f /install/.tautulli.lock ]] || exit 0

venv=/opt/.venv/tautulli
# a migration cut short (below): the pyenv venv comes back while pyenv is still there, and moves again
if [[ -d $venv.pyenv ]]; then
    if [[ -d /opt/pyenv ]]; then
        rm -rf "$venv"
        mv "$venv.pyenv" "$venv"
    else
        rm -rf "$venv.pyenv"
    fi
fi

# Tautulli ran on a Python 3.11 that pyenv built where the system Python is 3.12 or newer: its venv moves to the
# system Python, which Tautulli supports, then pyenv goes, as only Tautulli used it. The pyenv venv stays until
# Tautulli starts on the new one (a stopped Tautulli is not started to check)
if grep -q '^home = /opt/pyenv/' "$venv/pyvenv.cfg" 2> /dev/null; then
    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python
    apt_install python3-venv
    active=$(systemctl is-active tautulli)
    systemctl stop tautulli
    mv "$venv" "$venv.pyenv"
    # a subshell: python3_venv exits on failure
    if (python3_venv tautulli tautulli) && { [[ $active != active ]] || systemctl start tautulli >> "$log" 2>&1; }; then
        pyenv_remove
        rm -rf "$venv.pyenv"
        echo_info "Tautulli now runs on the system Python, pyenv (/opt/pyenv) is removed"
    else
        systemctl stop tautulli
        rm -rf "$venv"
        mv "$venv.pyenv" "$venv"
        [[ $active == active ]] && systemctl start tautulli
        echo_warn "Tautulli still runs on pyenv's Python: run box update again (see $log)"
    fi
fi

# Tautulli used to be installed without a login, open to the network or behind nginx without a password. It gets the
# master's login when it has none, or still has the random one Tautulli 2.19 sets and only writes in its log. Done once
# (swizdb tautulli/login-migrated), so that a login the admin turns off later is left off
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli
[[ -f $tautulli_config ]] || exit 0
swizdb get tautulli/login-migrated > /dev/null 2>&1 && exit 0
password=$(sed -n 's/^http_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
generated=$(sed -n 's/^http_generated_password = "\?\([^"]*\)"\?$/\1/p' "$tautulli_config")
if [[ -n $password && $password != "$generated" ]]; then
    swizdb set tautulli/login-migrated 1
    exit 0
fi

master=$(_get_master_username)
active=$(systemctl is-active tautulli)
systemctl stop tautulli
if tautulli_set_password "$master" "$(_get_user_password "$master")"; then
    swizdb set tautulli/login-migrated 1
    echo_info "Tautulli's login is now ${master}, with the master password"
fi
[[ $active == active ]] && systemctl start tautulli
exit 0

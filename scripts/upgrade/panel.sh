#!/bin/bash
# Temporary upgrade script for the panel until panel becomes more self-sufficient

if [[ -f /install/.panel.lock ]]; then
    restart_needed=0
    if ! dpkg -s acl > /dev/null 2>&1; then
        echo_progress_start "Modifying ACLs for swizzin group to prevent panel issues"
        apt_install acl
        for u in $(_get_user_list); do
            _home_acl "$u" >> ${log} 2>&1
        done
        echo_progress_done
        restart_needed=1
    fi
    # older installs cloned it from liaralabs, which GitHub only redirects while no repository takes that name
    if [[ $(sudo -u swizzin git -C /opt/swizzin remote get-url origin 2> /dev/null) == *liaralabs/swizzin_dashboard* ]]; then
        sudo -u swizzin git -C /opt/swizzin remote set-url origin https://github.com/swizzin/swizzin_dashboard.git
    fi
    sudo -u swizzin git -C /opt/swizzin fetch origin master >> ${log} 2>&1 || {
        echo_error "Failed to fetch latest commits for panel"
        exit 1
    }
    new_commits_count=$(sudo -u swizzin git -C /opt/swizzin rev-list --count HEAD..origin/master 2>> "$log")
    if [[ $new_commits_count -gt 0 ]]; then
        echo_progress_start "Downloading latest panel commits"
        sudo -u swizzin git -C /opt/swizzin pull >> ${log} 2>&1 || { PANELRESET=1; }
        if [[ $PANELRESET == 1 ]]; then
            echo_warn "Working around unclean git repo"
            sudo -u swizzin git -C /opt/swizzin fetch origin master >> ${log} 2>&1
            # as swizzin, which owns /opt/swizzin: root would follow a link planted in it
            (cd / && runuser -u swizzin -- cp -a /opt/swizzin/core/custom /opt/swizzin/core/custom.tmp)
            sudo -u swizzin git -C /opt/swizzin reset --hard origin/master >> ${log} 2>&1
            (cd / && runuser -u swizzin -- mv /opt/swizzin/core/custom.tmp/* /opt/swizzin/core/custom/) >> ${log} 2>&1
            (cd / && runuser -u swizzin -- rm -rf /opt/swizzin/core/custom.tmp)
        fi
        echo_progress_done "Commits pulled"
        restart_needed=1
    fi

    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python
    if ! python3_check_reqs swizzin /opt/swizzin/requirements.txt >> ${log} 2>&1; then
        echo_progress_start "Installing updated requirements for panel"
        python3_venv_run swizzin pip install --upgrade pip wheel >> ${log} 2>&1
        python3_venv_run swizzin pip install -r /opt/swizzin/requirements.txt >> ${log} 2>&1 || echo_warn "The panel's python dependencies failed to install, see ${log}"
        echo_progress_done
        restart_needed=1
    fi

    if [[ $restart_needed -eq 1 ]]; then
        echo_progress_start "Restarting Panel"
        systemctl restart panel
        echo_progress_done "Done!"
        echo_success "Panel upgraded"
    else
        echo_info "Panel is already up to date"
    fi
fi

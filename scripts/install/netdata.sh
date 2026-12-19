#! /bin/bash
# Netdata installer for swizzin
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata

# no login of its own: it listens on a socket for nginx only, which lets in the master only
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Web server not detected. Install nginx, then install Netdata again."
    exit 1
fi

echo_progress_start "Adding Netdata's apt repository"
netdata_apt_source || {
    echo_error "The Netdata signing key could not be downloaded"
    exit 1
}
apt_update
echo_progress_done

# before its first start: its restart and crash reports, and the trackers its dashboard loads, are on by default
mkdir -p /etc/netdata
touch /etc/netdata/.opt-out-from-anonymous-statistics
# masked during apt: started, it listens on port 19999 of every address, without a login. It starts once its socket
# setting is written
apt_install_masked netdata -- netdata

echo_progress_start "Configuring nginx"
if ! bash /etc/swizzin/scripts/nginx/netdata.sh || ! systemctl enable -q --now netdata || ! netdata_listens_socket; then
    # left running on its port, it would show the server's state to every local account without a password
    systemctl disable -q --now netdata
    echo_error "Netdata could not be restricted to its socket for nginx, so it was stopped and disabled. Fix the cause, then run box install netdata again, or remove it: touch /install/.netdata.lock, then box remove netdata"
    exit 1
fi
systemctl reload nginx
echo_progress_done

echo_success "Netdata installed"
touch /install/.netdata.lock

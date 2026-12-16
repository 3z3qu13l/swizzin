#! /bin/bash
# Netdata installer for swizzin
# Author: liara

# no login of its own: it listens on a socket for nginx only, which lets in the master only
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Web server not detected. Install nginx, then install Netdata again."
    exit 1
fi

# an earlier removal of the netdata package masks its units, and reinstalling unmasks netdata.service only
systemctl unmask -q netdata.service netdata-updater.timer 2> /dev/null

echo_progress_start "Running netdata install script"
# shellcheck disable=SC2154 # log is exported by globals.sh
bash <(curl -Ssf --connect-timeout 10 --max-time 60 https://get.netdata.cloud/kickstart.sh 2>> "$log" || { echo "exit 1"; }) --non-interactive --stable-channel --disable-telemetry >> "$log" 2>&1 || {
    echo_error "Netdata install script failed, see $log"
    exit 1
}
echo_progress_done

echo_progress_start "Configuring nginx"
if ! bash /usr/local/bin/swizzin/nginx/netdata.sh; then
    # left running on its port, it would show the server's state to every local account without a password
    systemctl disable -q --now netdata netdata-updater.timer
    echo_error "Netdata could not be restricted to its socket for nginx, so it was stopped and disabled. Fix the cause, then run box install netdata again, or remove it with /usr/libexec/netdata/netdata-uninstaller.sh --yes -f (/opt/netdata/usr/libexec/netdata/netdata-uninstaller.sh for a static install)"
    exit 1
fi
systemctl reload nginx
echo_progress_done

echo_success "Netdata installed"
touch /install/.netdata.lock

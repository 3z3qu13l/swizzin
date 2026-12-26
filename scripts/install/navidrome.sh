#!/bin/bash
# navidrome installer
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

user="$(_get_master_username)"
http_port="4533" # default port used by navidrome

_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/navidrome.service <<- SERV
		[Unit]
		Description=Navidrome Music Server and Streamer compatible with Subsonic/Airsonic
		After=remote-fs.target network.target
		AssertPathExists=/home/${user}/.config/navidrome/

		[Install]
		WantedBy=multi-user.target

		[Service]
		User=${user}
		Group=${user}
		Type=exec
		ExecStart=/opt/navidrome/navidrome --configfile "/home/${user}/.config/navidrome/navidrome.toml"
		WorkingDirectory=/home/${user}/.config/navidrome/
		TimeoutStopSec=20
		KillMode=process
		Restart=on-failure

		# See https://www.freedesktop.org/software/systemd/man/systemd.exec.html
		DevicePolicy=closed
		NoNewPrivileges=yes
		$(unit_hide_keys "$user")
		PrivateTmp=yes
		PrivateUsers=yes
		ProtectControlGroups=yes
		ProtectKernelModules=yes
		ProtectKernelTunables=yes
		RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6
		RestrictNamespaces=yes
		RestrictRealtime=yes
		SystemCallFilter=~@clock @debug @module @mount @obsolete @reboot @setuid @swap
		ReadWritePaths=/home/${user}/.config/navidrome/

		# You can uncomment the following line if you're not using the jukebox This
		# will prevent navidrome from accessing any real (physical) devices
		#PrivateDevices=yes

		# You can change the following line to strict instead of full if you don't
		# want navidrome to be able to write anything on your filesystem outside of
		# /var/lib/navidrome.
		ProtectSystem=full

		# You can uncomment the following line if you don't have any media in /home/*.
		# This will prevent navidrome from ever reading/writing anything there.
		#ProtectHome=true

		# You can customize some Navidrome config options by setting environment variables here. Ex:
	SERV
    echo_progress_done "Navidrome service installed"
} 2>> "${log}"

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx for navidrome"
        navidrome_publish &>> "${log}" || {
            echo_error "nginx refused Navidrome's config, see $log"
            exit 1
        }
        echo_progress_done "Nginx configured for navidrome"
        echo_info "navidrome is now running on /navidrome"
    else
        navidrome_publish
        echo_info "navidrome is now running on port ${http_port}"
    fi
}

_ffmpegrequired() {
    if [[ ! -f /install/.ffmpeg.lock ]]; then
        bash /usr/local/bin/swizzin/install/ffmpeg.sh
    fi
}

_navidromedirectories() {
    echo_progress_start "Making data directory"
    _as_user "$user" mkdir -p "/home/${user}/.config/navidrome" "/home/$user/music" || {
        echo_error "Could not create Navidrome's folders for ${user}"
        exit 1
    }
    echo_progress_done "Data Directory created."
}

_navidromeconfig() {
    echo_progress_start "Installing configuration file"
    _keep_user_conf "$user" "/home/${user}/.config/navidrome/navidrome.toml" Port Address BaseUrl +EnableInsightsCollector <<- SERV || exit 1
		MusicFolder = "/home/$user/music"
		Port = "${http_port}"
		Address = "127.0.0.1"
		BaseUrl = ""
		EnableInsightsCollector = false
	SERV
    echo_progress_done "Configuration installed"
}

_navidromedirectories
_navidrome_download_latest
_navidromeconfig
_ffmpegrequired
_systemd

# on 127.0.0.1, and closed to the other local accounts, until the master is its admin
firststart_guard navidrome "$http_port"
systemctl enable -q --now navidrome.service &>> "${log}"
navidrome_create_admin || install_no_login navidrome Navidrome navidrome
firststart_drop navidrome
systemctl daemon-reload
_nginx
app_must_start Navidrome navidrome _navidrome_answers
touch "/install/.navidrome.lock"
echo_success "navidrome installed"

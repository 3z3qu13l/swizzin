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
    type="simple"
    if [[ $(systemctl --version | awk 'NR==1 {print $2}') -ge 240 ]]; then
        type="exec"
    fi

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
		Type=${type}
		ExecStart=/opt/navidrome/navidrome --configfile "/home/${user}/.config/navidrome/navidrome.toml"
		WorkingDirectory=/home/${user}/.config/navidrome/
		TimeoutStopSec=20
		KillMode=process
		Restart=on-failure

		# See https://www.freedesktop.org/software/systemd/man/systemd.exec.html
		DevicePolicy=closed
		NoNewPrivileges=yes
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
        navidrome_publish &>> "${log}"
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
    mkdir -p "/opt/navidrome"
    _as_user "$user" mkdir -p "/home/${user}/.config/navidrome" "/home/$user/music" || {
        echo_error "Could not create Navidrome's folders for ${user}"
        exit 1
    }
    echo_progress_done "Data Directory created."
}

_navidromeconfig() {
    echo_progress_start "Installing configuration file"
    _as_user "$user" tee "/home/${user}/.config/navidrome/navidrome.toml" > /dev/null <<- SERV
		MusicFolder = "/home/$user/music"
		Port = "${http_port}"
		Address = "127.0.0.1"
		BaseUrl = ""
	SERV
    echo_progress_done "Configuration installed"
}

_navidromedirectories
_navidrome_download_latest
_navidromeconfig
_ffmpegrequired
_systemd

# on 127.0.0.1 until the master is its admin
systemctl enable -q --now navidrome.service &>> "${log}"
admin_made=1
navidrome_create_admin install || admin_made=''
_nginx
# even closed: box remove needs it, box update opens it once the master is its admin
touch "/install/.navidrome.lock"
if [[ -z $admin_made ]]; then
    echo_error "Navidrome is installed but stays closed: the master is not its admin (see above)"
    exit 1
fi
echo_success "navidrome installed"

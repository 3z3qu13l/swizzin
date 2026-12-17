#!/bin/bash
# Dispatcharr installer: an IPTV stream and EPG manager, on its own HTTPS port behind nginx (it cannot run under a
# sub-path), with its own PostgreSQL database and Redis

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

# its web interface, WebSockets and static files share one address only through nginx
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Dispatcharr needs nginx: install nginx first"
    exit 1
fi
case "$(_os_arch)" in
    amd64 | arm64) ;;
    *)
        echo_error "$(_os_arch) is not supported by Dispatcharr"
        exit 1
        ;;
esac
user=$(_get_master_username)
datadir=$(_dispatcharr_datadir)
# the admin account is the master's, checked before anything is installed
pass=$(_get_user_password "$user")
if [[ -z $pass ]]; then
    echo_error "Could not read the master password (box chpasswd ${user})"
    exit 1
fi
# Dispatcharr's paths are fixed under /data: its units mount the data folder there, in their own namespace only
if [[ -e /data && ! -d /data ]] || [[ -L /data ]]; then
    echo_error "/data exists and is not a folder: Dispatcharr's services need /data as an empty folder to mount their data on"
    exit 1
fi
if mountpoint -q /data; then
    echo_warn "/data is a mount point: Dispatcharr's services mount ${datadir} over it and do not see its files; the server keeps seeing them"
fi

# the packages Dispatcharr brought, removed with it; an existing Redis or PostgreSQL stays. A failed install run
# again keeps the first list
added=$(swizdb get dispatcharr/packages)
for pkg in postgresql redis-server redis-tools; do
    check_installed "$pkg" || added+=" $pkg"
done
# ffmpeg probes and remuxes streams; python3-dev builds uWSGI
apt_install postgresql redis-server ffmpeg build-essential python3-dev
swizdb set dispatcharr/packages "$added"
# Dispatcharr runs its own Redis, with a password: the package's own one would wait on localhost without any
if [[ " $added " == *" redis-server "* ]]; then
    systemctl disable --now -q redis-server >> "$log" 2>&1
fi

echo_progress_start "Configuring Dispatcharr"
http_port=$(port 10001 32001)
ws_port=$http_port
while [[ $ws_port == "$http_port" ]]; do ws_port=$(port 10001 32001); done
redis_port=$http_port
while [[ $redis_port == "$http_port" || $redis_port == "$ws_port" ]]; do redis_port=$(port 10001 32001); done

runuser -u "$user" -- mkdir -p -m 700 "$datadir"
# the folders upstream's image creates in /data
for d in backups logos cache recordings uploads/m3us uploads/epgs m3us epgs plugins models scripts logs media; do
    runuser -u "$user" -- mkdir -p "$datadir/$d"
done
# systemd would create the empty mount point anyway; remove/dispatcharr.sh deletes it if this install made it
if [[ ! -e /data ]]; then
    mkdir -m 755 /data
    swizdb set dispatcharr/data-mountpoint yes
fi

mkdir -p "$dispatcharr_dir"
secret=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 64)
redis_pass=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 48)
# PostgreSQL through its socket, as the master's own role: peer authentication, no password
(
    umask 027
    cat > "$dispatcharr_env" <<- ENV
		DJANGO_SECRET_KEY=${secret}
		POSTGRES_HOST=/var/run/postgresql
		POSTGRES_DB=${dispatcharr_db}
		POSTGRES_USER=${user}
		POSTGRES_PASSWORD=
		REDIS_HOST=127.0.0.1
		REDIS_PORT=${redis_port}
		REDIS_PASSWORD=${redis_pass}
		DISPATCHARR_HTTP_PORT=${http_port}
		DISPATCHARR_WS_PORT=${ws_port}
		DISPATCHARR_INTERNAL_TS_BASE_URL=http://127.0.0.1:${http_port}
		DISPATCHARR_TRUSTED_PROXIES=127.0.0.1
		LANG=C.UTF-8
	ENV
    # a cache and a message queue only: nothing is saved to disk
    cat > "$dispatcharr_redis_conf" <<- REDIS
		bind 127.0.0.1
		port ${redis_port}
		requirepass ${redis_pass}
		save ""
		appendonly no
		supervised systemd
		daemonize no
		dir /tmp
		logfile ""
		loglevel warning
		timeout 300
	REDIS
)
chgrp "$user" "$dispatcharr_env" "$dispatcharr_redis_conf"
dispatcharr_write_uwsgi_ini

# the package creates no cluster when it was installed once before and removed without --purge
if [[ -z $(pg_lsclusters -h) ]]; then
    pg_createcluster --locale=C.UTF-8 --start "$(find /usr/lib/postgresql -mindepth 1 -maxdepth 1 -printf '%f\n' | sort -V | tail -1)" main >> "$log" 2>&1
fi
systemctl start postgresql >> "$log" 2>&1
# the master's role, dropped with Dispatcharr only if this install created it
if ! runuser -u postgres -- psql -tAq -v u="$user" <<< "SELECT 1 FROM pg_roles WHERE rolname = :'u'" | grep -q 1; then
    if ! runuser -u postgres -- createuser "$user" >> "$log" 2>&1; then
        echo_error "Could not create the PostgreSQL role ${user} (see $log)"
        exit 1
    fi
    swizdb set dispatcharr/pg-role yes
fi
owner=$(runuser -u postgres -- psql -tAq -v d="$dispatcharr_db" <<< "SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname = :'d'")
if [[ -z $owner ]]; then
    if ! runuser -u postgres -- createdb -E UTF8 -T template0 --locale=C.UTF-8 -O "$user" "$dispatcharr_db" >> "$log" 2>&1; then
        echo_error "Could not create the PostgreSQL database ${dispatcharr_db} (see $log)"
        exit 1
    fi
elif [[ $owner != "$user" ]]; then
    echo_error "PostgreSQL already has a ${dispatcharr_db} database, owned by ${owner}: rename or drop it first"
    exit 1
fi

cat > "$dispatcharr_redis_unit" <<- SERV
	[Unit]
	Description=Redis for Dispatcharr
	After=network.target

	[Service]
	Type=notify
	User=${user}
	Group=${user}
	ExecStart=/usr/bin/redis-server ${dispatcharr_redis_conf}
	Restart=on-failure
	RestartSec=5
	NoNewPrivileges=yes
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=yes
	ProtectKernelTunables=yes
	ProtectKernelModules=yes
	ProtectControlGroups=yes
	RestrictSUIDSGID=yes
	LockPersonality=yes

	[Install]
	WantedBy=multi-user.target
SERV

cat > "$dispatcharr_unit" <<- SERV
	[Unit]
	Description=Dispatcharr, IPTV stream and EPG manager
	After=network-online.target postgresql.service dispatcharr-redis.service
	Wants=network-online.target postgresql.service
	Requires=dispatcharr-redis.service

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${dispatcharr_current}
	EnvironmentFile=${dispatcharr_env}
	Environment=PATH=${dispatcharr_current}/env/bin:/usr/bin:/bin
	BindPaths=${datadir}:/data
	ExecStart=${dispatcharr_current}/env/bin/uwsgi --ini ${dispatcharr_uwsgi_ini}
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=30
	NoNewPrivileges=yes
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${datadir}
	ProtectKernelTunables=yes
	ProtectKernelModules=yes
	ProtectControlGroups=yes
	RestrictSUIDSGID=yes
	LockPersonality=yes

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
# restarted: a new install wrote a new password and port
systemctl enable -q dispatcharr-redis >> "$log" 2>&1
systemctl restart dispatcharr-redis >> "$log" 2>&1
echo_progress_done

dispatcharr_download_latest

echo_progress_start "Creating the Dispatcharr admin account"
# Dispatcharr's setup page would give the admin account to whoever opens it first
if ! dispatcharr_set_password "$user" "$pass"; then
    echo_error "Could not create the Dispatcharr account (see $log)"
    exit 1
fi
# the master's playlist and guide links, as the M3U and EPG ones close below
dispatcharr_xc_password "$user" || echo_warn "Could not set the Dispatcharr XC password of ${user} (see $log)"
if ! dispatcharr_close_m3u_epg; then
    echo_error "Could not close Dispatcharr's M3U and EPG links to local networks (see $log)"
    exit 1
fi
echo_progress_done

echo_progress_start "Configuring nginx for Dispatcharr"
bash /etc/swizzin/scripts/nginx/dispatcharr.sh || exit 1
systemctl reload nginx
echo_progress_done

systemctl enable -q dispatcharr >> "$log" 2>&1
systemctl restart dispatcharr >> "$log" 2>&1
if ! _dispatcharr_answers; then
    echo_error "Dispatcharr did not start (journalctl -u dispatcharr)"
    exit 1
fi
touch /install/.dispatcharr.lock

echo_success "Dispatcharr installed, on https://<your server>:$(nginx_conf_port "$dispatcharr_nginx_conf")"
echo_info "Log in with your swizzin master credentials"
echo_info "The M3U, EPG and HDHomeRun links ask no login: they are closed to every address.
Players use Xtream Codes links instead. A stream link works from anywhere once known"
echo_info "Your playlist and guide, with your XC password in place of <password> (cat ${dispatcharr_xc_file}, or the one set in Dispatcharr):
https://<your server>:$(nginx_conf_port "$dispatcharr_nginx_conf")/get.php?username=${user}&password=<password>&type=m3u_plus
https://<your server>:$(nginx_conf_port "$dispatcharr_nginx_conf")/xmltv.php?username=${user}&password=<password>"
echo_info "A Dispatcharr admin can run code as ${user} (plugins, connect scripts); logs: journalctl -u dispatcharr"

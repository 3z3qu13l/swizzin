#!/bin/bash
# organizr installation wrapper

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, organizr requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi

# its admin is the master with their swizzin password: an empty one (missing or damaged .info) would be accepted
if [[ -z $(_get_user_password "$(_get_master_username 2> /dev/null)") ]]; then
    echo_error "No password found for the master in /root/.master.info: Organizr's admin would have none"
    exit 1
fi

#This won't recurse into the nginx setup, please change that there manually if you wish to move it. I just found this convenient.
organizr_dir="/srv/organizr"

####### Source download
function organizr_install() {
    apt_install php-mysql php-sqlite3 sqlite3 php-xml php-zip openssl php-curl
    # its setup page makes admin whoever runs it: only organizr_setup's own request reaches it until then, with a token.
    # The conf is root's while it holds it: any local account could send it from 127.0.0.1. Before the clone: without
    # its conf, the default site would serve /srv/organizr as plain files
    setup_token=$(tr -dc A-Za-z0-9 < /dev/urandom | head -c 32)
    rm -f /etc/nginx/apps/organizr.conf
    (umask 077 && : > /etc/nginx/apps/organizr.conf)
    ORGANIZR_SETUP=$setup_token organizr_nginx

    if [[ ! -d $organizr_dir ]]; then
        echo_progress_start "Cloning the Organizr Repo"
        # shellcheck disable=SC2154 # log is exported by globals.sh
        git clone -b v2-master https://github.com/causefx/Organizr "$organizr_dir" --depth 1 >> "$log" 2>&1
        # while only root can write in the fresh clone
        chmod 0700 -R "$organizr_dir"
        chown -R www-data:www-data "$organizr_dir"
        echo_progress_done "Organizr cloned"
    fi

    if [[ ! -d $organizr_dir ]]; then
        echo_error "Failed to clone the repository"
        exit 1
    fi
}

# organizr_nginx: see nginx/organizr.sh, and its ORGANIZR_SETUP
function organizr_nginx() {
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/organizr.sh || exit 1
    systemctl reload nginx
    echo_progress_done
}

####### Databse bootstrapping
function organizr_setup() {
    mkdir "${organizr_dir}_db" -p
    # the folder only: what is in it, and the app's folder, Organizr wrote as www-data
    chown www-data:www-data "${organizr_dir}_db"
    # the database: every Organizr user's hash and API key
    chmod 700 "${organizr_dir}_db"
    _as_user www-data chmod 0700 -R "$organizr_dir"

    user=$(_get_master_username)
    pass=$(_get_user_password "$user")

    if [[ $user == "$pass" ]]; then
        echo_warn "Your username and password seem to be identical, please finish the Organizr setup manually."
    else

        api_key="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        hash_key="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        reg_pass="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"

        (umask 077 && cat > /root/.organizr) << EOF
api_key = $api_key
hash_key = $hash_key
reg_pass = $reg_pass
EOF
        echo_progress_start "Setting up the organizr database"

        # the fields go to curl on stdin: the password, keys and token stay out of the process list
        {
            printf 'header = "X-Swizzin-Setup: %s"\n' "$setup_token"
            for field in "license=personal" "username=${user}" "email=${user}@localhost" "password=${pass}" "hashKey=${hash_key}" \
                "registrationPassword=${reg_pass}" "api=${api_key}" "dbName=orgdb" "dbPath=${organizr_dir}_db"; do
                printf 'data-urlencode = "%s"\n' "$(_curl_quote "$field")"
            done
        } | curl -K - -sk --connect-timeout 10 --max-time 300 https://127.0.0.1/organizr/api/v2/wizard >> "$log" 2>&1

        #shellcheck source=sources/functions/php
        . /etc/swizzin/sources/functions/php
        reload_php_opcache
        # Organizr answers its errors in a body curl does not fail on: only its config tells the setup ran
        if organizr_setup_done; then
            echo_progress_done "Organizr database set up and configured"
        else
            echo_progress_done "Organizr refused its setup, see its answer in $log"
        fi
    fi
}
function organizr_f2b() {
    if ! command -v fail2ban-client > /dev/null; then
        echo_info "Fail2Ban is not installed: Organizr's failed logins are not banned"
        return
    fi
    echo_progress_start "Setting up Fail2Ban for organizr"

    touch /srv/organizr_db/organizrLoginLog.json
    cat > /etc/fail2ban/filter.d/organizr-auth.conf << EOF
[Definition]
failregex = ","username":"\S+","ip":"<HOST>","auth_type":"error"}*
ignoreregex =
EOF

    cat > /etc/fail2ban/jail.d/organizr-auth.conf << EOF
[organizr-auth]
enabled = true
port = http,https
filter = organizr-auth
logpath = /srv/organizr_db/organizrLoginLog.json
ignoreself = true
EOF

    fail2ban-client reload >> "$log" 2>&1
    echo_progress_done "Fail2Ban configured"
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr

organizr_install
touch /install/.organizr.lock
organizr_setup
# then behind the master's site password
organizr_nginx
chmod 644 /etc/nginx/apps/organizr.conf
if ! organizr_setup_done; then
    echo_warn "Organizr's setup is not done (see $log): finish it on /organizr/, behind your site password"
fi
organizr_f2b
echo_success "Organizr installed"
echo_info "Log in using your master credentials and configure your instance"

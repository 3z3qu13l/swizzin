#!/bin/bash
# organizr installation wrapper

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, organizr requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi

#This won't recurse into the nginx setup, please change that there manually if you wish to move it. I just found this convenient.
organizr_dir="/srv/organizr"

####### Source download
function organizr_install() {
    apt_install php-mysql php-sqlite3 sqlite3 php-xml php-zip openssl php-curl
    # its setup page makes admin whoever runs it: only the server reaches it while organizr_setup runs. Before the
    # clone: without its conf, the default site would serve /srv/organizr as plain files
    organizr_nginx --setup

    if [[ ! -d $organizr_dir ]]; then
        echo_progress_start "Cloning the Organizr Repo"
        git clone -b v2-master https://github.com/causefx/Organizr $organizr_dir --depth 1 >> "$log" 2>&1
        chown -R www-data:www-data $organizr_dir
        chmod 0700 -R $organizr_dir
        echo_progress_done "Organizr cloned"
    fi

    if [[ ! -d $organizr_dir ]]; then
        echo_error "Failed to clone the repository"
        exit 1
    fi
}

# organizr_nginx [--setup]: see nginx/organizr.sh
function organizr_nginx() {
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/organizr.sh "$@"
    systemctl reload nginx
    echo_progress_done
}

####### Databse bootstrapping
function organizr_setup() {
    mkdir ${organizr_dir}_db -p
    chown -R www-data:www-data ${organizr_dir}_db
    chmod 0700 -R $organizr_dir

    user=$(cut -d: -f1 < /root/.master.info)
    pass=$(cut -d: -f2- < /root/.master.info)

    if [[ $user == "$pass" ]]; then
        echo_warn "Your username and password seem to be identical, please finish the Organizr setup manually."
    else

        api_key="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        hash_key="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        reg_pass="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        form_key="$(printf %s "$hash_key" | php -r 'echo password_hash(substr(stream_get_contents(STDIN), 2, 10), PASSWORD_BCRYPT);')"

        (umask 077 && cat > /root/.organizr) << EOF
api_key = $api_key
hash_key = $hash_key
reg_pass = $reg_pass
EOF
        echo_progress_start "Setting up the organizr database"

        # the fields go to curl on stdin: the password and keys stay out of the process list
        for field in "license=personal" "username=${user}" "email=${user}@localhost" "password=${pass}" "hashKey=${hash_key}" \
            "registrationPassword=${reg_pass}" "api=${api_key}" "dbName=orgdb" "dbPath=${organizr_dir}_db" "formKey=${form_key}_db"; do
            printf 'data-urlencode = "%s"\n' "$(_curl_quote "$field")"
        done | curl --location --request POST 'https://127.0.0.1/organizr/api/v2/wizard' \
            --header 'content-type: application/x-www-form-urlencoded' \
            --header 'charset: UTF-8' \
            --header 'Content-Encoding: gzip' \
            --header 'Content-Type: application/x-www-form-urlencoded' \
            -K - -sk >> "$log" 2>&1

        # sleep 10
        curl -k https://127.0.0.1/organizr/api/functions.php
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
ignoreip = 127.0.0.1/24
EOF

    fail2ban-client reload >> "$log" 2>&1
    echo_progress_done "Fail2Ban configured"
}

organizr_addusers() {
    #TODO implement when organizr API supports this
    echo_warn "Remember to manually create accounts for the user(s) in Organizr!"
}

#Catch script being called with parameter
if [[ -n $1 ]]; then
    users=$1

    organizr_addusers
    exit 0
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
organizr_install
touch /install/.organizr.lock
organizr_setup
# then without the site password once Organizr has its admin, with it otherwise
organizr_nginx
if ! organizr_setup_done; then
    echo_warn "Organizr's setup is not done (see $log): finish it on /organizr/, behind your site password, then run box update to take that password away"
fi
# Removing master because that's already done in the _setup
# shellcheck disable=SC2034 #(while addusers is commented)
mapfile -t users < <(_get_user_list | grep -vw "$(_get_master_username)")
organizr_addusers
organizr_f2b
echo_success "Organizr installed"
echo_info "Log in using your master credentials and configure your instance"

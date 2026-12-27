#!/bin/bash
#################################################################################
# Installation script for swizzin
# Many credits to QuickBox for the package repo
#
# Package installers copyright QuickBox.io (2017) where applicable.
# All other work copyright Swizzin (2017)
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

echo "Starting Swizzin installation"

if [[ $EUID -ne 0 ]]; then
    echo "Swizzin setup requires user to be root. su or sudo -s and run again ..."
    exit 1
fi

# checked before anything changes on the server (apt, the clone of swizzin)
# shellcheck disable=SC1091 # /etc/os-release is the server's file, not in the repo
os=$(. /etc/os-release && echo "$ID $VERSION_CODENAME")
if [[ ! $os =~ ^(debian (bookworm|trixie)|ubuntu (noble|resolute))$ ]]; then
    echo "This release ($os) is not supported: swizzin runs on Debian 12 or 13 and Ubuntu 24.04 or 26.04"
    exit 1
fi
# the installed system, not the kernel: 32-bit Raspberry Pi OS boots a 64-bit kernel on a Pi 4 or 5
arch=$(dpkg --print-architecture)
if [[ ! $arch =~ ^(amd64|arm64)$ ]]; then
    echo "$arch is not supported: swizzin runs on amd64 (x86_64) and arm64 (aarch64) only"
    exit 1
fi

# nginx (www-data) and the users read what the scripts create: under a hardened umask (077) sites answer 500
umask 022

export log=/root/logs/swizzin.log
mkdir -p /root/logs
touch "$log"

# Setting up /etc/swizzin
#shellcheck disable=SC2120
function _source_setup() {
    echo -e "...\tInstalling git"                                   # The one true dependency
    apt-get update -q >> "$log" 2>&1                                # Force update just in case sources were never pulled
    apt-get install -o DPkg::Lock::Timeout=600 git -y -qq >> "$log" # DO NOT PUT MORE DEPENDENCIES HERE
    echo -e "\tGit Installed"                                       # All dependencies go to scripts/update/10-dependencies.sh

    if [[ "$*" =~ '--local' ]]; then
        RelativeScriptPath=$(dirname "${BASH_SOURCE[0]}")
        if [[ ! -e /etc/swizzin ]]; then # If there is no valid file or dir there...
            ln -sr "$RelativeScriptPath" /etc/swizzin
            echo "The directory where the setup script is located is symlinked to /etc/swizzin"
        else
            touch /etc/swizzin/.dev.lock
            echo "/etc/swizzin/.dev.lock created"
        fi
        echo "Best of luck and please follow the contribution guidelines cheerio"
    elif [[ ! -e /etc/swizzin && ! -L /etc/swizzin ]] || [[ -d /etc/swizzin && -z $(ls -A /etc/swizzin) ]]; then
        echo -e "...\tCloning swizzin repo to localhost"
        # globals.sh, which sets git's limit for box, is not there yet
        GIT_TERMINAL_PROMPT=0 git -c http.lowSpeedLimit=1024 -c http.lowSpeedTime=60 clone https://github.com/3z3qu13l/swizzin.git /etc/swizzin >> "${log}" 2>&1 || {
            echo "Could not clone swizzin: see $log and run setup again"
            exit 1
        }
        echo -e "\tSwizzin cloned!"
    elif [[ ! -f /etc/swizzin/sources/globals.sh ]]; then
        echo "/etc/swizzin exists but is not a swizzin copy: move it away (or delete it) and run setup again"
        exit 1
    else
        echo -e "\tUsing the existing /etc/swizzin ($(git -C /etc/swizzin remote get-url origin 2> /dev/null))"
    fi

    ln -sfn /etc/swizzin/scripts/ /usr/local/bin/swizzin
    #shellcheck source=sources/globals.sh
    . /etc/swizzin/sources/globals.sh

    # Set correct permissions on swizzin files
    bash /etc/swizzin/scripts/update/04-setpermissions.sh
    echo
}
_source_setup "$@"

echo_log_only "$os on $arch"
function _option_parse() {
    # BOX_PASSWORD=<password> bash setup.sh: out of the process list, which every account can read
    if [[ -n $BOX_PASSWORD ]]; then pass=$BOX_PASSWORD; fi
    unset BOX_PASSWORD
    while test $# -gt 0; do
        case "$1" in
            --user)
                shift
                user="$1"
                echo_info "User = $user"
                ;;
            --pass | --password)
                shift
                pass="$1"
                [[ -n $pass ]] && echo_warn "Every account on this server can read a --pass in the process list while setup runs: give it as BOX_PASSWORD=<password> bash setup.sh, or in an --env file"
                ;;
            --skip-cracklib)
                export SKIPCRACKLIB=true
                echo_info "Cracklib will be skipped"
                ;;
            --domain)
                shift
                export LE_HOSTNAME="$1"
                export LE_DEFAULTCONF=yes
                export LE_BOOL_CF=no
                echo_info "Domain = $LE_HOSTNAME, Used in default nginx config = $LE_DEFAULTCONF"
                ;;
            --local)
                # _source_setup, which runs first, reads it
                ;;
            --test)
                export test=true
                echo_info "test = $test"
                ;;
            --env)
                shift
                if [[ ! -f $1 ]]; then
                    echo_error "File does not exist"
                    exit 1
                fi
                envfile="$1"
                # echo_info also writes to $log: mask the value of any line naming a secret (pass, token, key, _api, secret, claim; any case)
                echo_info "Parsing env variables from $envfile:\n$(grep -v '^#' "$envfile" | sed -E '/(pass|token|_api|key|secret|claim)/I s/=.*/=********/')"

                # anything which begins with a cap is exported; sourced, so quotes and trailing comments are bash's
                if grep -v '^#' "$envfile" | grep '^[A-Z]' -q; then
                    set -a
                    # shellcheck source=/dev/null # the admin's own env file
                    source <(grep -v '^#' "$envfile" | grep '^[A-Z]')
                    set +a
                fi

                # anything with a lowercase will get sourced
                if grep -v '^#' "$envfile" | grep '^[a-z]' -q; then
                    # shellcheck source=/dev/null # the admin's own env file
                    source <(grep -v '^#' "$envfile" | grep '^[a-z]') # | read -d $'\x04' name -
                fi

                # If packages were in env, make the installArray
                if [[ -n $packages ]]; then
                    readarray -td: installArray < <(printf '%s' "$packages")
                fi
                unattend=true
                export SKIPCRACKLIB=true
                ;;
            --unattend)
                unattend=true
                ;;
            --post-command)
                shift
                postcommand="$1"
                echo_info "Post-install command = \"$postcommand\""
                ;;
            -*)
                echo_error "Error: Invalid option: $1"
                exit 1
                ;;
            *)
                installArray+=("$1")
                ;;
        esac
        shift
    done

    # Generate a password if it is specifically empty, for a new master only
    if [[ -z $pass && -n ${pass+x} && ! -f /root/.master.info ]]; then
        pass="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"
        echo_info "Generating random password"
        echo -e "\tPass = $pass"
    fi

    if [[ $unattend = "true" ]]; then
        # hushes errors that happen when no package is being
        touch /root/results
        touch /root/results2
    fi

    if [[ ${#installArray[@]} -gt 0 ]]; then
        echo_info "Application install picker will be skipped"
        priority=(nginx rtorrent deluge qbittorrent)
        for i in "${installArray[@]}"; do
            #shellcheck disable=SC2199,SC2076
            if [[ " ${priority[@]} " =~ " ${i} " ]]; then
                echo "$i" >> /root/results
                echo_log_only "$i added to install queue 1"
            else
                echo "$i" >> /root/results2
                echo_log_only "$i added to install queue 2"
            fi
        done
    fi
}
# setup's own scratch files: a failed run leaves them, and the next run would install their apps too
rm -f /root/results /root/results2 /root/guis
_option_parse "$@"

# A run after a failure keeps the master the first one created: box adduser would make a second master, leaving the
# first a sudo account swizzin no longer lists, or change the same one's system and web password but not its apps'
function _existing_master() {
    [[ -f /root/.master.info ]] || return 0
    local master
    master=$(_get_master_username)
    if [[ -z $master ]]; then
        echo_error "/root/.master.info names no user: put the master's user:password line back in it, then run setup again"
        exit 1
    fi
    # the file outlives the account when /root comes from a backup
    if ! id -u "$master" > /dev/null 2>&1; then
        echo_error "/root/.master.info names ${master}, who has no account on this server: move that file away, then run setup again"
        exit 1
    fi
    if [[ -n $user && $user != "$master" ]]; then
        echo_error "This server's master is ${master}, and setup does not change it: run setup again with --user ${master} (or user=${master} in the --env file) or none, then add ${user} with box adduser ${user}"
        # the app queues _option_parse just wrote for this run
        rm -f /root/results /root/results2 /root/guis
        exit 1
    fi
    if [[ -n $pass && $pass != "$(_get_user_password "$master")" ]]; then
        echo_warn "The password given is not used: ${master} keeps their password. box chpasswd ${master} changes it everywhere"
    fi
    echo_info "Using the existing master ${master}"
    user=$master
    pass=
    unset pass
}
_existing_master

_os() {
    if [ ! -d /install ]; then mkdir /install; fi
    if [ ! -d /root/logs ]; then mkdir /root/logs; fi
}

function _preparation() {
    echo_info "Preparing system"
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    apt_update # Do this because sometimes the system install is so fresh it's got a good stam but it is "empty"
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    apt_upgrade

    if ! bash /etc/swizzin/scripts/update/10-dependencies.sh; then
        echo_error "Dependencies failed to install\nPlease reveiw the log file and try again.\nFeel free to visit our Discord in case you need assistance."
        exit 1
    fi

    bash /etc/swizzin/scripts/update/07-ptrace.sh
    bash /etc/swizzin/scripts/update/08-bbr.sh
    bash /etc/swizzin/scripts/update/11-fail2ban.sh

    # with its own section: /etc/systemd/system.conf may be missing, and a line added there outside [Manager] is ignored
    mkdir -p /etc/systemd/system.conf.d
    printf '[Manager]\nDefaultLimitNOFILE=500000\n' > /etc/systemd/system.conf.d/swizzin-nofile.conf
    echo_progress_done "Setup succesful"
    echo
}

function _intro() {
    whiptail --title "Swizzin seedbox installer" --msgbox "Yo, what's up? Let's install this swiz." 7 43
}

function _adduser() {
    echo_info "Creating master user"
    export SETUP_USER=true # This sets whiptail in box adduser
    # in the environment: an argument would show the password in the process list for the whole install
    BOX_PASSWORD="$pass" UNATTEND="${unattend}" bash /etc/swizzin/scripts/box adduser "$user" || {
        echo_error "Installation aborted!"
        exit 1
    }
    unset SETUP_USER
    pass=
    unset pass
    echo_log_only "User initialised"
}

function _choices() {
    packages=()
    extras=()
    guis=()
    locks=(nginx rtorrent deluge qbittorrent swizdash autobrr vsftpd ffmpeg quota transmission)
    for i in "${locks[@]}"; do
        app=${i}
        if [[ ! -f /install/.$app.lock ]]; then
            packages+=("$i" '""')
        fi
    done
    whiptail --title "Install Software" --checklist --noitem --separate-output "Choose your clients and core features." 15 26 7 "${packages[@]}" 2> /root/results || exit 1
    results=/root/results
    if grep -q rtorrent "$results"; then
        gui=(rutorrent flood)
        for i in "${gui[@]}"; do
            app=${i}
            if [[ ! -f /install/.$app.lock ]]; then
                guis+=("$i" '""')
            fi
        done
        whiptail --title "rTorrent GUI" --checklist --noitem --separate-output "Optional: Select a GUI for rtorrent" 15 26 7 "${guis[@]}" 2> /root/guis || exit 1
        readarray -t guis < /root/guis
        for gui in "${guis[@]}"; do
            sed -i "/rtorrent/a $gui" /root/results
        done
        rm -f /root/guis
    fi
    mapfile -t allapps < <(find /usr/local/bin/swizzin/install -type f -printf "%f\n" | cut -d "." -f 1 | sort -d)
    for i in "${allapps[@]}"; do
        if ! grep -qx "$i" "$results"; then
            extras+=("$i" '""')
        fi
    done
    whiptail --title "Install Software" --checklist --noitem --separate-output "Make some more choices ^.^ Or don't. idgaf" 15 26 7 "${extras[@]}" 2> /root/results2 || exit 1
}

function _check_results() {
    results=/root/results
    # ruTorrent and swizdash need nginx, installed before them (/root/results). The command line and --env queue them in
    # /root/results2. First, so that the apache2 check below sees an nginx added here
    local app
    for app in rutorrent swizdash; do
        if grep -qsx "$app" /root/results /root/results2 && ! grep -qsx nginx /root/results && [[ ! -f /install/.nginx.lock ]]; then
            if [[ $unattend == "true" ]]; then
                echo_info "${app} needs nginx: nginx is installed too"
                echo nginx >> /root/results
            elif (whiptail --title "nginx conflict" --yesno --yes-button "Install nginx" --no-button "Skip ${app}" "WARNING: ${app} is to be installed without nginx. To continue, the installer must either install nginx or skip ${app}." 8 78); then
                echo nginx >> /root/results
            else
                sed -i "/^${app}\$/d" /root/results /root/results2 2> /dev/null
            fi
        fi
    done

    if grep -qs nginx "$results"; then
        if [[ -n $(pidof apache2) ]]; then
            # exported for the nginx install, which asks otherwise. Unattended: disabled, which can be undone
            if [[ -n $apache2 && ! $apache2 =~ ^(purge|disable)$ ]]; then
                echo_warn "apache2 must be purge or disable: \"$apache2\" is read as disable"
                export apache2=disable
            elif [[ -n $apache2 || $unattend == "true" ]]; then
                export apache2=${apache2:-disable}
            elif (whiptail --title "apache2 conflict" --yesno --yes-button "Purge it!" --no-button "Disable it" "WARNING: The installer has detected that apache2 is already installed. To continue, the installer must either purge apache2 or disable it." 8 78); then
                export apache2=purge
            else
                export apache2=disable
            fi
        fi
    fi
    if grep -qs rtorrent "$results"; then
        #shellcheck source=sources/functions/rtorrent
        . /etc/swizzin/sources/functions/rtorrent
        whiptail_rtorrent
    fi
    if grep -qs deluge "$results"; then
        #shellcheck source=sources/functions/deluge
        . /etc/swizzin/sources/functions/deluge
        whiptail_deluge
    fi
    if grep -qs qbittorrent "$results"; then
        #shellcheck source=sources/functions/qbittorrent
        . /etc/swizzin/sources/functions/qbittorrent
        whiptail_qbittorrent
    fi
    if grep -qs transmission "$results"; then
        #shellcheck source=sources/functions/transmission
        . /etc/swizzin/sources/functions/transmission
        whiptail_transmission_source
    fi
}

function _prioritize_results() {
    if grep -q nginx "$results"; then
        sed -i '/nginx/d' /root/results
        echo "" >> /root/results
        sed -i '1s/^/nginx\n/' /root/results
    fi
}

function _install() {
    begin=$(date +"%s")
    if [[ -s /root/results ]]; then
        # shellcheck disable=SC2046 # one app per word: the splitting also drops the empty lines
        if UNATTEND="$unattend" bash /etc/swizzin/scripts/box install $(< /root/results); then rm /root/results; else install_failed=true; fi
        showTimer=true
    fi
    if [[ -s /root/results2 ]]; then
        # shellcheck disable=SC2046 # one app per word: the splitting also drops the empty lines
        if UNATTEND="$unattend" bash /etc/swizzin/scripts/box install $(< /root/results2); then rm /root/results2; else install_failed=true; fi
        showTimer=true
    fi
    termin=$(date +"%s")
    difftimelps=$((termin - begin))
    [[ $showTimer = true ]] && echo_info "Package installation took $((difftimelps / 60)) minutes and $((difftimelps % 60)) seconds"
}

function _post() {
    echo
    echo

    user=$(_get_master_username)

    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    ip=$(server_ip)
    # shellcheck disable=SC2016 # matches the literal line $PATH:...
    if ! grep -q -ow '^export PATH=$PATH:/usr/local/bin/swizzin$' ~/.bashrc; then
        echo "export PATH=\$PATH:/usr/local/bin/swizzin" >> /root/.bashrc
    fi
    echo "Defaults    secure_path = /usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/bin/swizzin" > /etc/sudoers.d/secure_path
    if [[ $os == ubuntu* ]]; then
        echo 'Defaults  env_keep -="HOME"' > /etc/sudoers.d/env_keep
    fi
    chmod 440 /etc/sudoers.d/secure_path /etc/sudoers.d/env_keep 2> /dev/null

    if [[ $install_failed == true ]]; then
        echo_warn "Swizzin is installed, but some apps are not: see the errors above, then box install <app> to retry"
    else
        printf '%s' "$term_bell"
        echo_success "Swizzin installation complete!"
    fi
    if [[ -f /install/.nginx.lock ]]; then
        echo_info "Seedbox can be accessed at https://${ip}"
        echo_info "The root address answers 403 forbidden: open each app at its own path$([[ -f /install/.swizdash.lock ]] && echo ', or swizdash below')"
        if [[ -f /install/.swizdash.lock ]]; then
            echo_info "swizdash is at https://${ip}:$(grep -oP 'listen \K[0-9]+' /etc/nginx/sites-enabled/swizdash | head -1), every user logs in to it with their own password"
        fi
    fi

    if [[ -f /install/.deluge.lock ]]; then
        delugewebport=$(grep port /home/"${user}"/.config/deluge/web.conf | cut -d: -f2 | cut -d"," -f1)
        delugedaemonport=$(grep daemon_port /home/"${user}"/.config/deluge/core.conf | cut -d: -f2 | cut -d"," -f1)
        echo_info "Your deluge daemon port is $delugedaemonport\nYour deluge web port is $delugewebport"
    fi

    if [[ -f /var/run/reboot-required ]]; then
        echo_warn "The server requires a reboot to finalise this installation. Please reboot now."
    else
        echo_info "You can now use the box command to manage swizzin features, e.g. \`box install nginx swizdash\`"
    fi
    echo_docs getting-started/box-basics
    #
    # Run the bash_completion installer from the update folder
    bash /etc/swizzin/scripts/update/bash_completion.sh
}

_run_tests() {
    if [[ $test = "true" ]] || [ -f /etc/swizzin/.test.lock ]; then
        bash /etc/swizzin/scripts/box test || return 1
    fi

}

_run_post() {
    if [[ -n $postcommand ]]; then
        echo_progress_start "Executing post-install commands"
        if bash -c "$postcommand"; then
            echo_progress_done "Post-install commands finished"
        else
            echo_warn "Post-install commands failed"
            return 1
        fi
    fi
}

_os
_preparation
## If install is attended, do the nice intro
if [[ $unattend != "true" ]]; then
    if [[ -z "$user" ]] && [[ -z "$pass" ]]; then # If password AND username are empty
        _intro
    fi
fi

[[ -f /root/.master.info ]] || _adduser
#If setup is attended and there are no choices, go get some apps
if [[ $unattend != "true" ]] && [[ ${#installArray[@]} -eq 0 ]]; then _choices; fi
_check_results
_prioritize_results
_install
_post
_run_post || setup_failed=true
_run_tests || setup_failed=true
[[ $install_failed != true && $setup_failed != true ]] || exit 1

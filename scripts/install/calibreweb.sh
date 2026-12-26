#!/bin/bash
# Flying Sausages 2020 for swizzin
#calibreweb installer

calibrewebdir="/opt/calibreweb"
clbWebUser="calibreweb" # or make this master user?

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibreweb
. /etc/swizzin/sources/functions/calibreweb
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# the code would go inside a folder left by an earlier install
if [[ -e $calibrewebdir ]]; then
    echo_error "$calibrewebdir already exists. Delete /opt/calibreweb and /opt/.venv/calibreweb before installing again"
    exit 1
fi

master=$(_get_master_username)

# _get_user_password prints nothing without a password file for that user: calibre-web's admin would keep admin123
calibreweb_pass="$(_get_user_password "$master")"
if [[ -z $calibreweb_pass ]]; then
    echo_error "No password found for $master, needed for calibreweb's admin account"
    exit 1
fi

calibre_library_path "$master"

if [[ ! -f /install/.calibre.lock ]]; then    # If it's not installed from swizzin
    if [ ! -e "$CALIBRE_LIBRARY_PATH" ]; then # If the default location does not exist OR the variable is not set...
        echo_warn "Calibre not installed, and no alternative library path is specified."
        echo_info "While having a calibre library is functionally required to use calibreweb, the calibreweb installer will not fail without it. You can create a calibre library at a later stage."
        # CALIBREWEB_INSTALL_CALIBRE=yes or no answers without a question
        if [[ $CALIBREWEB_INSTALL_CALIBRE == yes ]] || { [[ -z $CALIBREWEB_INSTALL_CALIBRE ]] && ask "Install Calibre through swizzin now?" Y; }; then
            bash /etc/swizzin/scripts/install/calibre.sh || {
                echo_info "Installer failed, please try again"
                exit 1
            }
        fi
    fi
fi

# _calibreweb_failed <message>: ends the install with it, what it made taken away so that it can run again. The app.db box
# remove kept stays in $calibreweb_kept, which is only deleted once calibre-web is installed
function _calibreweb_failed() {
    _firststart_forget calibreweb
    remove_unit calibreweb
    python3_venv_remove calibreweb
    rm_owned_dir "$calibrewebdir"
    [[ -f $calibreweb_kept ]] && echo_info "The kept users, shelves and settings are in ${calibreweb_kept}: if they are the cause, move that file away first"
    echo_error "$1. Run box install calibreweb again once the cause is fixed"
    exit 1
}

function _install_dependencies_calibreweb() {
    apt_install unzip imagemagick
}

function _install_calibreweb() {
    apt_install python3-pip python3-dev python3-venv

    echo_progress_start "Downloading calibreweb source code archive"
    tag=$(github_latest_version janeczku/calibre-web) || {
        echo_error "Failed to query github"
        exit 1
    }

    # private to root: a local user could create a fixed /tmp folder first and swap the code before it moves to /opt
    cw_tmp=$(mktemp -d) || exit 1
    tmp_cleanup_add "$cw_tmp"
    wget -q --timeout=30 --tries=3 "https://github.com/janeczku/calibre-web/archive/refs/tags/${tag}.zip" -O "$cw_tmp/calibreweb.zip" >> "$log" 2>&1 || {
        echo_error "Failed to download source code"
        exit 1
    }

    echo_progress_done

    echo_progress_start "Extracting archive"
    unzip "$cw_tmp/calibreweb.zip" -d "$cw_tmp/src" >> "$log" 2>&1 || {
        echo_error "Failed to extract the source code"
        exit 1
    }
    subdir=$(ls "$cw_tmp/src")
    mv "$cw_tmp/src/$subdir" "$calibrewebdir" || {
        echo_error "Could not move calibreweb to $calibrewebdir"
        exit 1
    }
    if [[ -f $calibreweb_kept ]]; then
        if ! cp "$calibreweb_kept" "$calibrewebdir/app.db"; then
            rm -rf "$calibrewebdir"
            echo_error "Could not copy $calibreweb_kept, the kept users, shelves and settings"
            exit 1
        fi
        # the port the install waits on and nginx sends to
        python3 -I -c 'import sqlite3, sys; c = sqlite3.connect(sys.argv[1]); c.execute("UPDATE settings SET config_port = 8083"); c.commit()' "$calibrewebdir/app.db" 2>> "$log"
        echo_info "calibre-web uses its kept users, shelves and settings again"
    fi
    echo_progress_done

    echo_progress_start "Creating users and setting permissions"
    useradd "$clbWebUser" --system -d "$calibrewebdir" >> "$log" 2>&1
    chown -R "$clbWebUser:$clbWebUser" "$calibrewebdir"
    # app.db holds the admin hash and the mail settings
    chmod 700 "$calibrewebdir"
    # Calibre-web edits the library, and gets nothing else of the home
    if [[ -d $CALIBRE_LIBRARY_PATH ]]; then
        out=$(_media_acl "$clbWebUser" "$CALIBRE_LIBRARY_PATH" rwX 2>&1) || echo_warn "calibreweb cannot reach $CALIBRE_LIBRARY_PATH: $out"
    else
        echo_info "Once your Calibre library exists, run: box media-access calibreweb <library folder>"
    fi
    echo_progress_done

    python3_venv "$clbWebUser" calibreweb

    echo_progress_start "Installing python dependencies"
    # shellcheck disable=SC2024 # root writes its own log: the app account must not
    sudo -u "${clbWebUser}" bash -c "/opt/.venv/calibreweb/bin/pip3 install -r $calibrewebdir/requirements.txt" >> "$log" 2>&1 || {
        _calibreweb_failed "calibreweb's python dependencies failed to install, see $log"
    }
    #fuck ldap. all my homies hate ldap
    sed '/ldap/Id' -i "$calibrewebdir/optional-requirements.txt"
    # Google Drive: PyDrive2 wants cryptography below 44, calibre-web 50 and up. pip then picks an old pyOpenSSL that
    # fails on that cryptography, and calibre-web crashes at start (#351). Without it, calibre-web turns Google Drive off
    sed '/^PyDrive2/Id' -i "$calibrewebdir/optional-requirements.txt"
    # held to requirements.txt: the optional ones moved certifi out of its range, which box update then reinstalled
    # shellcheck disable=SC2024 # root writes its own log: the app account must not
    sudo -u "${clbWebUser}" bash -c "/opt/.venv/calibreweb/bin/pip3 install -r $calibrewebdir/optional-requirements.txt -c $calibrewebdir/requirements.txt" >> "$log" 2>&1 || {
        _calibreweb_failed "calibreweb's optional python dependencies failed to install, see $log"
    }
    echo_progress_done
}

_install_kepubify() {
    echo_progress_start "Installing kepubify"
    kepubify_install
    echo_progress_done
}

_nginx_calibreweb() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Setting up nginx conf"
        bash /etc/swizzin/scripts/nginx/calibreweb.sh || exit 1
        systemctl reload nginx
        echo_progress_done
    else
        echo_warn_open calibre-web "http://<your server>:8083"
    fi
}

_systemd_calibreweb() {
    local listen=""
    # behind nginx from its first start, when its admin still has the default password admin123: nginx/calibreweb.sh
    # only moves a calibre-web installed before nginx
    [[ -f /install/.nginx.lock ]] && listen=" -i 127.0.0.1"
    echo_progress_start "Creating and enabling systemd services"
    cat > /etc/systemd/system/calibreweb.service << EOF
[Unit]
Description=calibreweb

[Service]
# keys-visible: its own account, no user's keys are open to it
User=$clbWebUser
NoNewPrivileges=yes
Type=simple
ExecStart=/opt/.venv/calibreweb/bin/python3 $calibrewebdir/cps.py${listen}
WorkingDirectory=$calibrewebdir
Environment=PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin:/opt/.venv/calibreweb/bin
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload -q 2>&1 | tee -a "$log"
    systemctl enable -q --now calibreweb.service 2>&1 | tee -a "$log"
    echo_progress_done
}

_setup_calibreweb() {
    local library="" renamed=""
    echo_progress_start "Setting the admin password and the library"
    # calibre-web creates app.db before it answers
    wait_http --status 200 http://127.0.0.1:8083 60 -L --insecure || {
        _calibreweb_failed "calibreweb did not start within 60 seconds, see journalctl -u calibreweb"
    }
    # calibre-web keeps its settings in memory and writes them all back: app.db is changed while it is stopped
    systemctl stop calibreweb
    if _test_as "$clbWebUser" -r "$CALIBRE_LIBRARY_PATH/metadata.db"; then
        library=$CALIBRE_LIBRARY_PATH
    fi
    # the password on stdin, out of the process list
    if ! printf '%s' "$calibreweb_pass" | calibreweb_set_admin "$library" >> "$log" 2>&1; then
        # kept settings whose admin account has another name keep its login; never the default one
        [[ -f $calibreweb_kept && $(calibreweb_admin_state) == renamed ]] ||
            _calibreweb_failed "Could not set calibreweb's admin password, see $log"
        renamed=1
    fi
    echo_progress_done
    if [[ -z $library ]]; then
        echo_warn "calibreweb cannot read a Calibre library in $CALIBRE_LIBRARY_PATH: set it in its Admin page, Edit Calibre Database Configuration"
    fi
    if [[ -n $renamed ]]; then
        echo_info "calibre-web keeps the logins and the library of its kept settings, which have no account named admin: log in with yours"
        return
    fi
    echo_info "Please use the username \"admin\" (literally that, NOT your master username) and the password of $master to log in to calibreweb"
}

_install_dependencies_calibreweb
_install_calibreweb
_install_kepubify
# its port answers no other machine or local account until the install has set the admin password (admin123 before)
firststart_offline calibreweb 8083
_systemd_calibreweb
_setup_calibreweb
# after the password: /calibreweb has no site password, and nginx reaches calibre-web from 127.0.0.1
_nginx_calibreweb
# while it is stopped: a restart right after a start waits for its stop timeout, then kills it
firststart_online calibreweb
systemctl start calibreweb

touch /install/.calibreweb.lock
rm -f "$calibreweb_kept"
echo_success "calibreweb installed"
echo_docs "applications/calibreweb#post-install"

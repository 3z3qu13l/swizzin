#!/bin/bash
# Flying Sausages 2020 for swizzin
#calibreweb installer

calibrewebdir="/opt/calibreweb"
clbWebUser="calibreweb" # or make this master user?

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [ -z "$CALIBRE_LIBRARY_USER" ]; then
    if ! CALIBRE_LIBRARY_USER="$(swizdb get calibre/library_user)"; then
        CALIBRE_LIBRARY_USER=$(_get_master_username)
        swizdb set "calibre/library_user" "$CALIBRE_LIBRARY_USER"
    fi
else
    echo_info "Setting calibre/library_user = $CALIBRE_LIBRARY_USER"
    swizdb set "calibre/library_user" "$CALIBRE_LIBRARY_USER"
fi

# _get_user_password prints nothing without /root/<user>.info: calibre-web's admin would keep admin123
calibreweb_pass="$(_get_user_password "$CALIBRE_LIBRARY_USER")"
if [[ -z $calibreweb_pass ]]; then
    echo_error "No password found for $CALIBRE_LIBRARY_USER, needed for calibreweb's admin account"
    exit 1
fi

if [ -z "$CALIBRE_LIBRARY_PATH" ]; then
    if ! CALIBRE_LIBRARY_PATH="$(swizdb get calibre/library_path)"; then
        CALIBRE_LIBRARY_PATH="/home/$CALIBRE_LIBRARY_USER/Calibre Library"
        swizdb set "calibre/library_path" "$CALIBRE_LIBRARY_PATH"
    fi
else
    echo_info "Setting calibre/library_path = $CALIBRE_LIBRARY_PATH"
    swizdb set "calibre/library_path" "$CALIBRE_LIBRARY_PATH"
fi

if [[ ! -f /install/.calibre.lock ]]; then    # If it's not installed from swizzin
    if [ ! -e "$CALIBRE_LIBRARY_PATH" ]; then # If the default location does not exist OR the variable is not set...
        echo_warn "Calibre not installed, and no alternative library path is specified."
        echo_info "While having a calibre library is functionally required to use calibreweb, the calibreweb installer will not fail without it. You can create a calibre library at a later stage."
        if ask "Install Calibre through swizzin now?" Y; then
            bash /etc/swizzin/scripts/install/calibre.sh || {
                echo_info "Installer failed, please try again"
                exit 1
            }
        fi
    fi
fi

function _install_dependencies_calibreweb() {
    apt_install unzip imagemagick
}

function _install_calibreweb() {
    apt_install python3-pip python3-dev python3-venv
    mkdir -p /opt/.venv/calibreweb
    echo_progress_start "Creating venv for calibreweb"
    python3 -m venv /opt/.venv/calibreweb
    echo_progress_done "Venv created"

    echo_progress_start "Downloading calibreweb source code archive"
    tag=$(github_latest_version janeczku/calibre-web) || {
        echo_error "Failed to query github"
        exit 1
    }

    wget -q "https://github.com/janeczku/calibre-web/archive/refs/tags/${tag}.zip" -O /tmp/calibreweb.zip >> $log 2>&1 || {
        echo_error "Failed to download source code"
        exit 1
    }

    echo_progress_done

    echo_progress_start "Extracting archive"
    unzip /tmp/calibreweb.zip -d /tmp/calibrewebdir >> $log 2>&1
    subdir=$(ls /tmp/calibrewebdir)
    mv /tmp/calibrewebdir/"$subdir" $calibrewebdir
    echo_progress_done

    echo_progress_start "Creating users and setting permissions"
    useradd $clbWebUser --system -d "$calibrewebdir" >> $log 2>&1
    chown -R $clbWebUser:$clbWebUser $calibrewebdir
    chown -R ${clbWebUser}: /opt/.venv/calibreweb
    # Calibre-web edits the library, and gets nothing else of the home
    if [[ -d $CALIBRE_LIBRARY_PATH ]]; then
        out=$(_media_acl $clbWebUser "$CALIBRE_LIBRARY_PATH" rwX 2>&1) || echo_warn "calibreweb cannot reach $CALIBRE_LIBRARY_PATH: $out"
    else
        echo_info "Once your Calibre library exists, run: box media-access calibreweb <library folder>"
    fi
    echo_progress_done

    echo_progress_start "Installing python dependencies"
    sudo -u ${clbWebUser} bash -c "/opt/.venv/calibreweb/bin/pip3 install -r $calibrewebdir/requirements.txt" >> $log 2>&1
    #fuck ldap. all my homies hate ldap
    sed '/ldap/Id' -i $calibrewebdir/optional-requirements.txt
    # held to requirements.txt: the optional ones moved certifi out of its range, which box update then reinstalled
    sudo -u ${clbWebUser} bash -c "/opt/.venv/calibreweb/bin/pip3 install -r $calibrewebdir/optional-requirements.txt -c $calibrewebdir/requirements.txt" >> $log 2>&1
    echo_progress_done
}

_install_kepubify() {
    echo_progress_start "Installing kepubify"
    wget -q "https://github.com/pgaskin/kepubify/releases/download/v3.1.2/kepubify-linux-64bit" -O /tmp/kepubify >> $log 2>&1
    chmod a+x /tmp/kepubify
    mv /tmp/kepubify /usr/local/bin/kepubify
    #TODO and figure out if it's needed for all cases or not
    echo_progress_done
}

_nginx_calibreweb() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Setting up nginx conf"
        bash /etc/swizzin/scripts/nginx/calibreweb.sh
        systemctl reload nginx
        echo_progress_done
    else
        echo_info "calibreweb will be accessible on port 8083"
    fi
}

_systemd_calibreweb() {
    echo_progress_start "Creating and enabling systemd services"
    cat > /etc/systemd/system/calibreweb.service << EOF
[Unit]
Description=calibreweb

[Service]
User=$clbWebUser
Type=simple
ExecStart=/opt/.venv/calibreweb/bin/python3 $calibrewebdir/cps.py
WorkingDirectory=$calibrewebdir
Environment=PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin:/opt/.venv/calibreweb/bin

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload -q 2>&1 | tee -a $log
    systemctl enable -q --now calibreweb.service 2>&1 | tee -a $log
    echo_progress_done
}

_setup_calibreweb() {
    local library=""
    echo_progress_start "Setting the admin password and the library"
    # calibre-web creates app.db before it answers
    timeout 60 bash -c 'while [[ "$(curl -q -L --insecure -s -o /dev/null -w ''%{http_code}'' http://127.0.0.1:8083)" != "200" ]]; do sleep 1; echo_log_only "waiting on calibreweb to come up..."; done' || {
        systemctl disable -q --now calibreweb
        echo_error "calibreweb did not start within 60 seconds, see journalctl -u calibreweb. Delete /opt/calibreweb and /opt/.venv/calibreweb before installing again"
        exit 1
    }
    # calibre-web keeps its settings in memory and writes them all back: app.db is changed while it is stopped
    systemctl stop calibreweb
    if _test_as $clbWebUser -r "$CALIBRE_LIBRARY_PATH/metadata.db"; then
        library=$CALIBRE_LIBRARY_PATH
    fi
    # The password comes on stdin, out of the process list, hashed as calibre-web does. Its password rules
    # (8 characters with a digit, a lower and an upper case letter and a special character) only apply to
    # its own forms and to cps.py -s, so a simpler master password is set too
    printf '%s' "$calibreweb_pass" | runuser -u $clbWebUser -- /opt/.venv/calibreweb/bin/python3 -I -c '
import sqlite3, sys
from werkzeug.security import generate_password_hash
con = sqlite3.connect(sys.argv[1], timeout=30)
with con:
    if con.execute("UPDATE user SET password = ? WHERE name = ?", (generate_password_hash(sys.stdin.read()), "admin")).rowcount != 1:
        sys.exit("no admin user in " + sys.argv[1])
    if sys.argv[2]:
        con.execute("UPDATE settings SET config_calibre_dir = ?", (sys.argv[2],))
' "$calibrewebdir/app.db" "$library" >> "$log" 2>&1 || {
        systemctl disable -q calibreweb
        echo_error "Could not set calibreweb's admin password, see $log. Delete /opt/calibreweb and /opt/.venv/calibreweb before installing again"
        exit 1
    }
    systemctl start calibreweb
    echo_progress_done
    if [[ -z $library ]]; then
        echo_warn "calibreweb cannot read a Calibre library in $CALIBRE_LIBRARY_PATH: set it in its Admin page, Edit Calibre Database Configuration"
    fi
    echo_info "Please use the username \"admin\" (literally that, NOT your master username) and the password of $CALIBRE_LIBRARY_USER to log in to calibreweb"
}

_install_dependencies_calibreweb
_install_calibreweb
_install_kepubify
_systemd_calibreweb
_nginx_calibreweb
_setup_calibreweb

touch /install/.calibreweb.lock
echo_success "calibreweb installed"
echo_docs "applications/calibreweb#post-install"

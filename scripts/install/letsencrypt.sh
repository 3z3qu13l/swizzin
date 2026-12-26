#!/bin/bash
# Let's Encrypt Installa
# nginx flavor by liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "This script is meant to be used in conjunction with nginx and it has not been installed. Please install nginx first and restart this installer."
    exit 1
fi

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
ip=$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')

if [[ -z $LE_HOSTNAME ]]; then
    echo_query "Enter domain name to secure with LE"
    read -re hostname
else
    hostname=$LE_HOSTNAME
fi
# written into nginx's server_name and the certificate's folder name
if [[ ! $hostname =~ ^[A-Za-z0-9*.-]+$ ]]; then
    echo_error "Invalid domain name: $hostname"
    exit 1
fi

if [[ -z $LE_DEFAULTCONF ]]; then
    if ask "Do you want to apply this certificate to your swizzin default conf?"; then
        main=yes
    else
        main=no
    fi
else
    main=$LE_DEFAULTCONF
fi

if [[ -n $LE_CF_TOKEN ]] || [[ -n $LE_CF_API ]] || [[ -n $LE_CF_EMAIL ]] || [[ -n $LE_CF_ZONE ]]; then
    LE_BOOL_CF=yes
fi

if [[ -z $LE_BOOL_CF ]]; then
    if ask "Is your DNS managed by CloudFlare?"; then
        cf=yes
    else
        cf=no
    fi
else
    [[ $LE_BOOL_CF = "yes" ]] && cf=yes
    [[ $LE_BOOL_CF = "no" ]] && cf=no
fi

if [[ ${cf} == yes ]]; then

    if [[ -n $LE_CF_ZONE ]]; then
        LE_CF_ZONEEXISTS=no
    fi

    if [[ -z $LE_CF_ZONEEXISTS ]]; then
        if ask "Does the record for this subdomain already exist?"; then
            record=yes
        else
            record=no
        fi
    else
        [[ $LE_CF_ZONEEXISTS = "yes" ]] && record=yes
        [[ $LE_CF_ZONEEXISTS = "no" ]] && record=no
    fi

    # a token limited to the zone can do less than the global API key, which can change anything on the account
    token=$LE_CF_TOKEN
    if [[ -z $token && -z $LE_CF_API ]]; then
        echo_query "Cloudflare API token with Zone:Read and DNS:Edit on this zone only (recommended), or leave empty to give the global API key"
        read -r token
    fi

    if [[ -n $token ]]; then
        export CF_Token="${token}"
        # optional: acme.sh finds the zone with the token's Zone:Read when neither is given
        [[ -n $LE_CF_ZONE_ID ]] && export CF_Zone_ID="${LE_CF_ZONE_ID}"
        [[ -n $LE_CF_ACCOUNT_ID ]] && export CF_Account_ID="${LE_CF_ACCOUNT_ID}"
        valid=$(le_cf_api GET user/tokens/verify)
        # a token the account owns, not a user, is checked there
        if [[ -n $LE_CF_ACCOUNT_ID ]] && ! jq -e '.success == true' <<< "$valid" > /dev/null 2>&1; then
            valid=$(le_cf_api GET "accounts/${LE_CF_ACCOUNT_ID}/tokens/verify")
        fi
    else
        if [[ -z $LE_CF_API ]]; then
            echo_query "Enter CF API key"
            read -re api
        else
            api=$LE_CF_API
        fi

        if [[ -z $LE_CF_EMAIL ]]; then
            echo_query "CF Email"
            read -re email
        else
            email=$LE_CF_EMAIL
        fi

        export CF_Key="${api}"
        export CF_Email="${email}"

        valid=$(le_cf_api GET user)
    fi
    if ! jq -e '.success == true' <<< "$valid" > /dev/null 2>&1; then
        message="API CALL FAILED. DUMPING RESULTS:\n$valid"
        echo_error "$message"
        exit 1
    fi

    if [[ ${record} == no ]]; then

        if [[ -z $LE_CF_ZONE ]]; then
            echo_query "Zone Name (example.com)"
            read -re zone
        else
            zone=$LE_CF_ZONE
        fi
        if [[ -z $zone || ($hostname != "$zone" && $hostname != *".$zone") ]]; then
            echo_error "$hostname is not in the zone $zone"
            exit 1
        fi

        zoneid=$(le_cf_api GET "zones?name=$zone" | jq -r '.result[0].id // empty')
        if [[ -z $zoneid ]]; then
            echo_error "Cloudflare has no zone named $zone on this account"
            exit 1
        fi
        records=$(le_cf_api GET "zones/$zoneid/dns_records?type=A&name=$hostname")
        if ! jq -e '.success == true' <<< "$records" > /dev/null 2>&1; then
            echo_error "API CALL FAILED. DUMPING RESULTS:\n$records"
            exit 1
        elif jq -e --arg name "$hostname" 'any(.result[]?; .name == $name)' <<< "$records" > /dev/null 2>&1; then
            echo_info "DNS record for $hostname already exists, left unchanged"
        else
            # not proxied: Cloudflare's proxy only passes a few HTTP ports, and would cut SSH, FTP and the apps on their own port
            addrecord=$(le_cf_api POST "zones/$zoneid/dns_records" \
                "$(jq -nc --arg name "$hostname" --arg ip "$ip" '{type: "A", name: $name, content: $ip, proxied: false}')")
            if ! jq -e '.success == true' <<< "$addrecord" > /dev/null 2>&1; then
                message="API UPDATE FAILED. DUMPING RESULTS:\n$addrecord"
                echo_error "$message"
                exit 1
            else
                message="DNS record added for $hostname at $ip"
                echo_info "$message"
            fi
        fi
    fi
fi

apt_install socat

if [[ ! -f /root/.acme.sh/acme.sh ]]; then
    echo_progress_start "Installing ACME script"
    le_acme_install || {
        echo_error "Could not download, check (sha256) or install acme.sh ${le_acme_version}, see $log"
        exit 1
    }
    echo_progress_done
else
    le_acme_update
fi

mkdir -p "/etc/nginx/ssl/${hostname}"
chmod 700 /etc/nginx/ssl

/root/.acme.sh/acme.sh --set-default-ca --server letsencrypt >> "$log" 2>&1 || {
    echo_warn "Could not set default certificate authority to Let's Encrypt. Installing acme.sh ${le_acme_version} to retry."
    le_acme_install || {
        echo_error "Could not download, check (sha256) or install acme.sh ${le_acme_version}, see $log"
        exit 1
    }
    /root/.acme.sh/acme.sh --set-default-ca --server letsencrypt >> "$log" 2>&1 || {
        echo_error "Could not set default certificate authority to Let's Encrypt"
        exit 1
    }
    echo_info "acme.sh ${le_acme_version} installed"
}

if [[ $main == yes ]]; then
    # acme.sh --nginx finds the server block by its server_name: the main site gets the old one back if no certificate is installed
    # a short copy (full disk) put back would leave every app without its site
    if ! defaultconf_backup=$(mktemp) || ! cp /etc/nginx/sites-enabled/default "$defaultconf_backup"; then
        echo_error "Could not copy the main site's nginx config aside (full disk?): nothing is changed"
        exit 1
    fi
    trap 'cat "$defaultconf_backup" > /etc/nginx/sites-enabled/default; rm -f "$defaultconf_backup"; systemctl reload nginx >> "$log" 2>&1' EXIT
    sed -i "s/server_name .*;/server_name $hostname;/g" /etc/nginx/sites-enabled/default
fi

echo_progress_start "Registering certificates"
if [[ ${cf} == yes ]]; then
    /root/.acme.sh/acme.sh --force --issue --dns dns_cf -d "${hostname}" >> "$log" 2>&1 || {
        echo_error "Certificate could not be issued."
        exit 1
    }
else
    if [[ $main = yes ]]; then
        /root/.acme.sh/acme.sh --force --issue --nginx -d "${hostname}" >> "$log" 2>&1 || {
            echo_error "Certificate could not be issued."
            exit 1
        }
    else
        systemctl stop nginx
        /root/.acme.sh/acme.sh --force --issue --standalone -d "${hostname}" --pre-hook "systemctl stop nginx" --post-hook "systemctl start nginx" >> "$log" 2>&1 || {
            systemctl start nginx
            echo_error "Certificate could not be issued. Please check your info and try again"
            exit 1
        }
        sleep 1
        systemctl start nginx
    fi
fi
echo_progress_done "Certificate acquired"

echo_progress_start "Installing certificate"
/root/.acme.sh/acme.sh --force --install-cert -d "${hostname}" --key-file "/etc/nginx/ssl/${hostname}/key.pem" --fullchain-file "/etc/nginx/ssl/${hostname}/fullchain.pem" --ca-file "/etc/nginx/ssl/${hostname}/chain.pem" --reloadcmd "systemctl reload nginx" >> "$log" 2>&1
# acme.sh also fails when only the reload does: check the files instead
le_cert_ready "$hostname" || {
    echo_error "Certificate could not be installed. Please check your info and try again"
    exit 1
}
if [[ $main == yes ]]; then
    trap - EXIT
    rm -f "$defaultconf_backup"
    sed -i "s/ssl_certificate .*/ssl_certificate \/etc\/nginx\/ssl\/${hostname}\/fullchain.pem;/g" /etc/nginx/sites-enabled/default
    sed -i "s/ssl_certificate_key .*/ssl_certificate_key \/etc\/nginx\/ssl\/${hostname}\/key.pem;/g" /etc/nginx/sites-enabled/default
    nginx_hsts_default
    # the apps on their own HTTPS port copy the main site's certificate when their server block is written
    for app in /etc/swizzin/scripts/nginx/*.sh; do
        grep -qE 'nginx_(ssl_server|own)_head ' "$app" || continue
        app=${app##*/}
        app=${app%.sh}
        if [[ -f /install/.$app.lock ]]; then
            bash "/etc/swizzin/scripts/nginx/$app.sh" || echo_warn "The nginx config of $app was not written again (above)"
        fi
    done
fi
echo_progress_done "Certificate installed"

# Add LE certs to ZNC, if installed.
if [[ -f /install/.znc.lock ]]; then
    le_znc_hook
fi

# Add LE certs to VSFTPD, if installed.
if [[ -f /install/.vsftpd.lock ]]; then
    le_vsftpd_hook
    systemctl restart vsftpd
fi

if ! nginx_config_ok; then
    echo_error "nginx refused its config (above) and was not reloaded: fix it, then run systemctl reload nginx to use the new certificate"
    exit 1
fi
systemctl reload nginx

echo_success "Letsencrypt installed"

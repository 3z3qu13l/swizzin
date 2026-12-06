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
ip=$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')

if [[ -z $LE_HOSTNAME ]]; then
    echo_query "Enter domain name to secure with LE"
    read -e hostname
else
    hostname=$LE_HOSTNAME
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

if [[ $main == yes ]]; then
    sed -i "s/server_name .*;/server_name $hostname;/g" /etc/nginx/sites-enabled/default
fi

if [[ -n $LE_CF_TOKEN ]] || [[ -n $LE_CF_ZONE_ID ]] || [[ -n $LE_CF_API ]] || [[ -n $LE_CF_EMAIL ]] || [[ -n $LE_CF_ZONE ]]; then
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

    if [[ $hostname =~ (\.cf$|\.ga$|\.gq$|\.ml$|\.tk$) ]]; then
        echo_error "Cloudflare does not support API calls for the following TLDs: cf, .ga, .gq, .ml, or .tk"
        exit 1
    fi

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

    if [[ -n $LE_CF_TOKEN ]]; then
        token=$LE_CF_TOKEN
    elif [[ -z $LE_CF_API ]]; then
        echo_query "Cloudflare API token with the Zone > DNS > Edit permission on this zone (leave empty to use the Global API Key)"
        read -rs token
        echo
    fi

    if [[ -n $token ]]; then
        if [[ -z $LE_CF_ZONE_ID ]]; then
            echo_query "Zone ID (Overview page of the zone in Cloudflare)"
            read -e zoneid
        else
            zoneid=$LE_CF_ZONE_ID
        fi
        if [[ ! $zoneid =~ ^[0-9a-f]{32}$ ]]; then
            echo_error "The zone ID is the 32 characters shown on the zone's Overview page in Cloudflare"
            exit 1
        fi
        cf_auth="Authorization: Bearer $token"
        # with a zone ID, a token limited to that zone's DNS is enough for acme.sh
        export CF_Token="$token"
        export CF_Zone_ID="$zoneid"

        valid=$(le_cf_api "$cf_auth" GET "zones/$zoneid")
        if [[ $valid != *"\"success\":true"* ]]; then
            message="API CALL FAILED. DUMPING RESULTS:\n$valid"
            echo_error "$message"
            exit 1
        fi
        zone=$(grep -Po '"name": *"\K[^"]*' <<< "$valid" | head -1)
        if grep -qs '^SAVED_CF_Key=' /root/.acme.sh/account.conf; then
            echo_warn "acme.sh showed the Global API Key in the process list at each issuance and renewal: once every domain of this server uses a token, roll the key in Cloudflare (My Profile > API Tokens > Global API Key)"
        fi
    else
        if [[ -z $LE_CF_API ]]; then
            echo_query "Enter CF Global API key"
            read -rs api
            echo
        else
            api=$LE_CF_API
        fi

        if [[ -z $LE_CF_EMAIL ]]; then
            echo_query "CF Email"
            read -e email
        else
            email=$LE_CF_EMAIL
        fi
        cf_auth="X-Auth-Email: $email"$'\n'"X-Auth-Key: $api"

        export CF_Key="${api}"
        export CF_Email="${email}"

        valid=$(le_cf_api "$cf_auth" GET user)
        if [[ $valid != *"\"success\":true"* ]]; then
            message="API CALL FAILED. DUMPING RESULTS:\n$valid"
            echo_error "$message"
            exit 1
        fi
        # acme.sh renews with the token saved in the domain conf before the key: drop a previous token
        for conf in /root/.acme.sh/"$hostname"{,_ecc}/"$hostname".conf; do
            [[ -f $conf ]] && sed -i '/^CF_Token=/d; /^CF_Zone_ID=/d; /^CF_Account_ID=/d' "$conf"
        done

        if [[ ${record} == no ]]; then
            if [[ -z $LE_CF_ZONE ]]; then
                echo_query "Zone Name (example.com)"
                read -e zone
            else
                zone=$LE_CF_ZONE
            fi
        fi
    fi

    if [[ -n $token || ${record} == no ]] && [[ -z $zone || ($hostname != "$zone" && $hostname != *".$zone") ]]; then
        echo_error "$hostname is not in the zone $zone"
        exit 1
    fi

    if [[ ${record} == no ]]; then
        if [[ -z $token ]]; then
            zoneid=$(le_cf_api "$cf_auth" GET "zones?name=$zone" | grep -Po '"id": *"\K[^"]*' | head -1)
            if [[ -z $zoneid ]]; then
                echo_error "Cloudflare has no zone named $zone on this account"
                exit 1
            fi
        fi
        records=$(le_cf_api "$cf_auth" GET "zones/$zoneid/dns_records?type=A&name=$hostname")
        if [[ $records != *"\"success\":true"* ]]; then
            echo_error "API CALL FAILED. DUMPING RESULTS:\n$records"
            exit 1
        elif [[ $records == *"\"name\":\"$hostname\""* ]]; then
            echo_info "DNS record for $hostname already exists, left unchanged"
        else
            # not proxied: Cloudflare's proxy only passes a few HTTP ports, and would cut SSH, FTP and the apps on their own port
            addrecord=$(le_cf_api "$cf_auth" POST "zones/$zoneid/dns_records" "{\"type\":\"A\",\"name\":\"$hostname\",\"content\":\"$ip\",\"proxied\":false}")
            if [[ $addrecord != *"\"success\":true"* ]]; then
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
    curl https://get.acme.sh | sh >> $log 2>&1
    echo_progress_done
fi

mkdir -p /etc/nginx/ssl/${hostname}
chmod 700 /etc/nginx/ssl

/root/.acme.sh/acme.sh --set-default-ca --server letsencrypt >> $log 2>&1 || {
    echo_warn "Could not set default certificate authority to Let's Encrypt. Upgrading acme.sh to retry."
    /root/.acme.sh/acme.sh --upgrade >> $log 2>&1 || {
        echo_error "Could not upgrade acme.sh."
        exit 1
    }
    /root/.acme.sh/acme.sh --set-default-ca --server letsencrypt >> $log 2>&1 || {
        echo_error "Could not set default certificate authority to Let's Encrypt"
        exit 1
    }
    echo_info "acme.sh has been upgraded successfully."
}

echo_progress_start "Registering certificates"
if [[ ${cf} == yes ]]; then
    /root/.acme.sh/acme.sh --force --issue --dns dns_cf -d ${hostname} >> $log 2>&1 || {
        echo_error "Certificate could not be issued."
        exit 1
    }
else
    if [[ $main = yes ]]; then
        /root/.acme.sh/acme.sh --force --issue --nginx -d ${hostname} >> $log 2>&1 || {
            echo_error "Certificate could not be issued."
            exit 1
        }
    else
        systemctl stop nginx
        /root/.acme.sh/acme.sh --force --issue --standalone -d ${hostname} --pre-hook "systemctl stop nginx" --post-hook "systemctl start nginx" >> $log 2>&1 || {
            echo_error "Certificate could not be issued. Please check your info and try again"
            exit 1
        }
        sleep 1
        systemctl start nginx
    fi
fi
echo_progress_done "Certificate acquired"

echo_progress_start "Installing certificate"
/root/.acme.sh/acme.sh --force --install-cert -d ${hostname} --key-file /etc/nginx/ssl/${hostname}/key.pem --fullchain-file /etc/nginx/ssl/${hostname}/fullchain.pem --ca-file /etc/nginx/ssl/${hostname}/chain.pem --reloadcmd "systemctl reload nginx" >> $log 2>&1
# acme.sh also fails when only the reload does: check the files instead
le_cert_ready "$hostname" || {
    echo_error "Certificate could not be installed. Please check your info and try again"
    exit 1
}
if [[ $main == yes ]]; then
    sed -i "s/ssl_certificate .*/ssl_certificate \/etc\/nginx\/ssl\/${hostname}\/fullchain.pem;/g" /etc/nginx/sites-enabled/default
    sed -i "s/ssl_certificate_key .*/ssl_certificate_key \/etc\/nginx\/ssl\/${hostname}\/key.pem;/g" /etc/nginx/sites-enabled/default
    # the apps on their own HTTPS port copy the main site's certificate when their server block is written
    for app in superstation uptimekuma swizdash; do
        if [[ -f /install/.$app.lock ]]; then
            bash /etc/swizzin/scripts/nginx/$app.sh || echo_warn "$app keeps its previous certificate"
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

systemctl reload nginx

echo_success "Letsencrypt installed"

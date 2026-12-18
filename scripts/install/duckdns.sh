#! /bin/bash
# Duck DNS installer
# Flying_sausages 2020 swizzin gplv3
# shellcheck disable=SC2154

# duck_subdomain and duck_token: the names read before DUCKDNS_*, kept for old unattended files
DUCKDNS_SUBDOMAIN=${DUCKDNS_SUBDOMAIN:-$duck_subdomain}
DUCKDNS_TOKEN=${DUCKDNS_TOKEN:-$duck_token}

##########################################################
# Gathering variables and gettin go-ahead
##########################################################
if [[ -z $DUCKDNS_SUBDOMAIN ]] || [[ -z $DUCKDNS_TOKEN ]]; then
    echo_info "This script requires an account at duckdns.org. You can always refer to the swizzin documentation for guidance.\n https://swizzin.ltd/applications/duckdns"
    echo_query "Would you like to continue?" "y/N"
    read -r yn || [[ -n $yn ]] || {
        echo_error "No terminal to answer: set DUCKDNS_SUBDOMAIN and DUCKDNS_TOKEN (unattended.example.env)"
        exit 1
    }
    case $yn in
        [Yy]*) : ;;
        *) exit 0 ;;
    esac
fi

if [[ -z $DUCKDNS_SUBDOMAIN ]]; then
    echo_query "Enter your full Duck DNS domain" "e.g mydomain.duckdns.org"
    read -r fulldomain
else
    fulldomain=$DUCKDNS_SUBDOMAIN
fi
fulldomain=${fulldomain,,}
subdomain=${fulldomain//.duckdns.org/}
# the subdomains (comma-separated, as DuckDNS accepts) and the token are written into a shell script and a URL
if [[ ! $subdomain =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]]; then
    echo_error "Invalid domain name. Program will now quit."
    exit 1
fi
echo_info "Domain set to $subdomain.duckdns.org"

if [[ -z $DUCKDNS_TOKEN ]]; then
    echo_query "Enter your Duck DNS Token value"
    read -rs token
    echo
    token=$(echo "$token" | tr -d '\040\011\012\015')
else
    token=$DUCKDNS_TOKEN
fi
if [[ ! $token =~ ^[A-Za-z0-9-]+$ ]]; then
    echo_error "Invalid Duck DNS token. Program will now quit."
    exit 1
fi

##########################################################
# Doing stuff
##########################################################

## Making script file and directories

duckPath="/opt/duckdns"
duckLog="$duckPath/duck.log"
duckScript="$duckPath/duck.sh"

echo_progress_start "Registering domain with Duck DNS"
mkdir -p "$duckPath"
rm -f "$duckLog"
# the script holds the token: readable by root only from its creation
(
    umask 077
    cat > "$duckScript" << EOS
subdomain=$subdomain
token=$token

echo url="https://www.duckdns.org/update?domains=\$subdomain&token=\$token&ip=" | curl -sS --connect-timeout 10 --max-time 30 -o $duckLog -K -
EOS
)
chmod 600 "$duckScript"

bash "$duckScript" >> "$log" 2>&1
response=$(cat "$duckLog" 2> /dev/null)
if [ "$response" != "OK" ]; then
    rm -rf "$duckPath"
    if crontab -l 2> /dev/null | grep -q "$duckPath/"; then
        crontab -l | grep -v "$duckPath/" | crontab -
    fi
    echo_error "Duck DNS did not update correctly. Please check your settings or run the setup again."
    exit 1
fi
echo_progress_done

## Installing into cron
echo_progress_start "Installing duckdns update script"
checkCron=$(crontab -l | grep -c "$duckScript")
if [ "$checkCron" -eq 0 ]; then
    crontab -l | {
        cat
        echo "*/5 * * * * bash $duckScript"
    } | crontab - >> "$log" 2>&1
fi
echo_progress_done

echo_success "Duck DNS setup succesfully completed!"
if [[ ! -f /install/.nginx.lock ]]; then
    echo_info "Install LetsEncrypt using the domain \"$subdomain.duckdns.org\" to get SSL encryption\nConsult https://swizzin.ltd/guides/troubleshooting for help with port forwarding."
fi
touch /install/.duckdns.lock

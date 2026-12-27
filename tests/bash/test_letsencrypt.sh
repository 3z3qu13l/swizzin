#!/bin/bash
# sources/functions/letsencrypt: what acme.sh runs after a renewal, the certificate vsftpd and ZNC serve, the folder nginx
# serves Let's Encrypt's checks from
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

restarted=
systemctl() { restarted+="$* "; }
nginx_config_ok() { true; }
site=/etc/nginx/sites-enabled/default
# certificate <host> [_ecc]: one of acme.sh's, installed for nginx
certificate() {
    mkdir -p "/etc/nginx/ssl/$1" "/root/.acme.sh/$1$2"
    echo cert >"/etc/nginx/ssl/$1/fullchain.pem"
    echo key >"/etc/nginx/ssl/$1/key.pem"
    printf '%s\n' "Le_Domain='$1'" "Le_PostHook=''" >"/root/.acme.sh/$1$2/$1.conf"
}
main_site() { sed -i "s/server_name .*;/server_name $1;/" "$site"; }

certificate old.example.com
certificate new.example.com _ecc
old=/root/.acme.sh/old.example.com/old.example.com.conf
new=/root/.acme.sh/new.example.com_ecc/new.example.com.conf
check "the conf of a certificate, ECC or not" "$old $new" "$(le_conf old.example.com) $(le_conf new.example.com)"
check_rc "of one acme.sh does not know" 1 le_conf none.example.com

le_set_posthook "$old" "echo 'a|b' && c; systemctl restart vsftpd"
check "a hook is read back as it was" "echo 'a|b' && c; systemctl restart vsftpd" "$(le_posthook "$old")"
check "without one of its commands" "echo 'a|b' && c" "$(le_posthook_without "$old" vsftpd)"
le_posthook_drop vsftpd
check "taken out of every certificate" "echo 'a|b' && c" "$(le_posthook "$old")"
echo "Le_PostHook='plain; text'" >/root/plain.conf
check "one acme.sh did not encode" "plain; text" "$(le_posthook /root/plain.conf)"
le_set_posthook "$old" ""

# the default site as swizzin writes it
nginx_http2_directive() { true; }
nginx_base_conf php-fpm
conf=/etc/vsftpd.conf
snakeoil='rsa_cert_file=/etc/ssl/certs/ssl-cert-snakeoil.pem
rsa_private_key_file=/etc/ssl/private/ssl-cert-snakeoil.key'
echo "$snakeoil" >"$conf"
le_vsftpd_hook >/dev/null
check "a main site without a name: vsftpd keeps its certificate" "$snakeoil" "$(cat "$conf")"
main_site old.example.com
le_vsftpd_hook >/dev/null
check "the main site's certificate" 'rsa_cert_file=/etc/nginx/ssl/old.example.com/fullchain.pem
rsa_private_key_file=/etc/nginx/ssl/old.example.com/key.pem' "$(cat "$conf")"
check "restarted now, and at each renewal" "try-restart vsftpd systemctl restart vsftpd" "$restarted$(le_posthook "$old")"
restarted=
le_vsftpd_hook >/dev/null
check "nothing to do the next time" " systemctl restart vsftpd" "$restarted $(le_posthook "$old")"
main_site new.example.com
le_vsftpd_hook >/dev/null
check "a new host name's certificate replaces it" 2 "$(grep -c '=/etc/nginx/ssl/new.example.com/' "$conf")"
# a valid one of another name, which the admin may have chosen for FTP
mkdir -p /etc/nginx/ssl/ftp.example.com
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=ftp.example.com -keyout /etc/nginx/ssl/ftp.example.com/key.pem \
    -out /etc/nginx/ssl/ftp.example.com/fullchain.pem 2>/dev/null
ftp_conf='rsa_cert_file=/etc/nginx/ssl/ftp.example.com/fullchain.pem
rsa_private_key_file=/etc/nginx/ssl/ftp.example.com/key.pem'
echo "$ftp_conf" >"$conf"
le_vsftpd_hook >/dev/null
check "another name's stays at box update" "$ftp_conf" "$(cat "$conf")"
le_vsftpd_hook main >/dev/null
check "not when the main site changes" 2 "$(grep -c '=/etc/nginx/ssl/new.example.com/' "$conf")"
kept_conf='rsa_cert_file=/etc/ssl/own.pem
rsa_private_key_file=/etc/ssl/own.key'
echo "$kept_conf" >"$conf"
le_vsftpd_hook >/dev/null
check "one of the admin's own stays" "$kept_conf" "$(cat "$conf")"

id znc >/dev/null 2>&1 || useradd --system znc
install -d -o znc /home/znc /home/znc/.znc
main_site old.example.com
le_znc_hook >/dev/null
check "ZNC gets the key and the certificate" "key cert znc" "$(paste -sd ' ' /home/znc/.znc/znc.pem) $(stat -c %U /home/znc/.znc/znc.pem)"
main_site new.example.com
le_znc_hook >/dev/null
check "a new host name's takes the place of the former one's copy" "0 1 1" \
    "$(le_posthook "$old" | grep -c znc.pem) $(le_posthook "$new" | grep -c znc.pem) $(le_posthook "$new" | grep -c vsftpd)"

le_webroot_add
le_webroot_add
check "the folder of the checks, once" 1 "$(grep -c "root $le_webroot;" "$site")"
check "in the port 80 block, above the redirect" "listen 80 default_server; root $le_webroot; return 301" \
    "$(grep -oE "listen 80 default_server;|root $le_webroot;|return 301" "$site" | paste -sd ' ')"
# acme.sh --nginx adds its own, a prefix location, to that block: nginx refuses two of them
check "as a regex location" 1 "$(grep -cF 'location ~ ^/\.well-known/acme-challenge/ {' "$site")"
served=
# the admin's own block answers any path with its page
curl() { if [[ -n $served ]]; then cat "$le_webroot/.well-known/acme-challenge/swizzin"; else echo "<html>a page</html>"; fi; }
check_rc "a name the admin's own server block answers for" 1 le_webroot_answers other.example.com
served=1
check_rc "one the main site answers for" 0 le_webroot_answers other.example.com
check "its test file is gone" "" "$(find "$le_webroot" -type f)"

server_ip() { echo "$address"; }
# record <server's address> <LE_IP> <typed>: the address of the DNS record, or the failure
record() {
    address=$1
    local LE_IP=$2 ip='' rc
    le_record_ip new.example.com <<<"$3" >/dev/null 2>&1
    rc=$?
    echo "$rc $ip"
}
_no_terminal() { return 0; }
check "a public address" "0 203.0.113.7" "$(record 203.0.113.7 "" "")"
check "172.32 and 100.128 are public" "0 172.32.0.1 0 100.128.0.1" "$(record 172.32.0.1 "" "") $(record 100.128.0.1 "" "")"
for private in 10.0.0.4 192.168.1.20 172.16.0.1 172.31.255.1 100.64.0.1 169.254.1.1; do
    check "a private one, nobody to ask: $private" "1 " "$(record "$private" "" "")"
done
check "LE_IP goes first" "0 203.0.113.7" "$(record 192.168.1.20 203.0.113.7 "")"
check "the own network, on purpose" "0 192.168.1.20" "$(record 192.168.1.20 192.168.1.20 "")"
_no_terminal() { return 1; }
check "asked for" "0 203.0.113.7" "$(record 192.168.1.20 "" 203.0.113.7)"
for typed in "" 203.0.113 203.0.113.256 203.0.113.7. 203.0.113.07 "203.0.113.7 x" example.com 2001:db8::1; do
    check "not an address: '$typed'" 1 "$(record 192.168.1.20 "" "$typed" | cut -c1)"
done

exit "$fails"

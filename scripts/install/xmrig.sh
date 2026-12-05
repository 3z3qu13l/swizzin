#!/bin/bash
# xmrig installer
# Author: liara
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(cut -d: -f1 < /root/.master.info)
noexec=$(grep "/tmp" /etc/fstab | grep noexec)
latest=$(github_latest_version xmrig/xmrig) || {
    echo_error "Could not find the latest xmrig release"
    exit 1
}

# xmrig accepts a donate-level from 1 to 99 (%)
fee=$XMRIG_DONATE_LEVEL
# no leading zero: the value goes into config.json as a JSON number
until [[ $fee =~ ^[1-9][0-9]?$ ]]; do
    echo_query "Donation to the xmrig developers, in % (1-99)" "1"
    read -r fee || [[ -n $fee ]] || {
        echo_error "No donation level given"
        exit 1
    }
    fee=${fee:-1}
done

address=$XMRIG_POOL
if [[ -z $address ]]; then
    address=pool.supportxmr.com:5555
    echo_query "Please enter your desired pool and port. Default: pool.supportxmr.com:5555"
    read -r custom
    address="${custom:-$address}"
fi

wallet=$XMRIG_WALLET
if [[ -z $wallet ]]; then
    echo_query "Enter the wallet address for the miner"
    read -r wallet
fi
if [[ -z $wallet ]]; then
    echo_error "A wallet address is required"
    exit 1
fi

apt_install screen git build-essential cmake libuv1-dev libmicrohttpd-dev libssl-dev libhwloc-dev

cd /tmp
echo_progress_start "Cloning xmrig"
git clone --depth 1 --single-branch --branch ${latest} https://github.com/xmrig/xmrig.git >> $log 2>&1
echo_progress_done

cd xmrig

if [[ -n $noexec ]]; then
    mount -o remount,exec /tmp
    noexec=1
fi
echo_progress_start "Building xmrig"
mkdir build
cd build
cmake .. >> $log 2>&1
make -j$(nproc) >> $log 2>&1
mv xmrig /usr/local/bin/
echo_progress_done

echo_progress_start "Configuring xmrig"
mkdir -p /home/${user}/.xmrig
cp ../src/config.json /home/${user}/.xmrig
chown -R ${user}: /home/${user}/.xmrig

sed -i 's/"coin":.*/"coin": "monero",/g' /home/${user}/.xmrig/config.json
sed -i 's/"nicehash":.*/"nicehash": true,/g' /home/${user}/.xmrig/config.json
sed -i "s/\"donate-level\":.*/\"donate-level\": ${fee},/" "/home/${user}/.xmrig/config.json"
sed -i "s/donate.v2.xmrig.com:3333/${address}/g" /home/${user}/.xmrig/config.json
sed -i "s/YOUR_WALLET_ADDRESS/${wallet}/g" /home/${user}/.xmrig/config.json
sed -i "s/YOUR_WALLET_ADDRESS/${wallet}/g" /home/${user}/.xmrig/config.json
cd /tmp
rm -rf xmrig

if [[ -n $noexec ]]; then
    mount -o remount,noexec /tmp
fi

if [[ -z $(grep vm.nr_hugepages=128 /etc/sysctl.conf) ]]; then
    echo "vm.nr_hugepages=128" >> /etc/sysctl.conf
    sysctl -p
fi

cat > /etc/systemd/system/xmrig.service << XMR
[Unit]
Description=xmrig miner
After=network.target

[Service]
Type=forking
User=$user
Group=$user
ExecStart=/usr/bin/screen -d -m -fa -S xmrig /usr/local/bin/xmrig -c /home/${user}/.xmrig/config.json
ExecStop=/usr/bin/screen -X -S xmrig quit

[Install]
WantedBy=multi-user.target
XMR

echo_progress_done

echo_progress_start
systemctl enable -q --now xmrig 2>&1 | tee -a $log
echo_done
touch /install/.xmrig.lock
echo_success "Xmrig Installed"

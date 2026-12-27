#!/bin/bash
# Runs the tests of swizzin's bash functions (tests/bash/test_*.sh), as root: sudo bash tests/bash/run.sh
# In a mount namespace of its own: /etc is a copy, and /root, /home, /install, /opt, /srv, /var/lib/swizzin and /var/log/rutorrent are
# empty folders in memory, so the accounts and files the tests make never reach the system. Safe on a server too

if [[ $(id -u) != 0 ]]; then
    echo "Run it as root: sudo bash $0" >&2
    exit 1
fi
repo=$(cd "$(dirname "$0")/../.." && pwd -P)

if [[ -z $SWIZZIN_TESTS_INSIDE ]]; then
    SWIZZIN_TESTS_INSIDE=1 exec unshare --mount --propagation private bash "$repo/tests/bash/run.sh"
fi

set -e
scratch=$(mktemp -d)
mount -t tmpfs tmpfs "$scratch"
mkdir "$scratch/etc" "$scratch/repo"
# the checkout may be under /root or /home, hidden below
mount --bind "$repo" "$scratch/repo"
cp -a /etc/. "$scratch/etc/"
rm -rf "$scratch/etc/swizzin" "$scratch/etc/nginx"
mkdir -p "$scratch"/etc/{swizzin,nginx/apps,nginx/sites-enabled,nginx/conf.d}
mount --bind "$scratch/etc" /etc
mount --bind "$scratch/repo" /etc/swizzin
for dir in /root /home /install /opt /srv /var/lib/swizzin /var/log/rutorrent; do
    # those a machine without swizzin lacks would stay on it
    [[ -d $dir ]] || made+=("$dir")
    mkdir -p "$dir"
    mount -t tmpfs -o mode=755 tmpfs "$dir"
done
mkdir -p /root/logs /root/.swizzin/users
set +e

failed=0
for test in /etc/swizzin/tests/bash/test_*.sh; do
    echo "== ${test##*/}"
    bash "$test" || failed=1
done
cd /
for dir in "${made[@]}"; do
    umount "$dir" && rmdir "$dir"
done
exit "$failed"

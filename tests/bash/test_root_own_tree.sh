#!/bin/bash
# root_own_tree (sources/functions/utils, sources/python/swizown.py): the whole tree is root's, and nothing outside it changes

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

mode() { stat -c '%U:%G %a' "$@" | paste -sd ' '; }

echo outside >/home/user1/outside
chown user1:user1 /home/user1/outside
chmod 600 /home/user1/outside
mkdir /home/user1/folder
chown user1:user1 /home/user1/folder
chmod 700 /home/user1/folder

tree=/opt/tree
mkdir -p "$tree/sub/deep"
echo a >"$tree/sub/deep/file"
echo b >"$tree/sub/program"
echo c >"$tree/sub/group program"
mkfifo "$tree/sub/pipe"
ln -s /home/user1/outside "$tree/sub/link"
ln -s /home/user1/folder "$tree/folder link"
chown -hR user1:user1 "$tree"
chmod 666 "$tree/sub/deep/file"
chmod 700 "$tree/sub/program"
chmod 610 "$tree/sub/group program"
chmod 777 "$tree" "$tree/sub"
chmod 700 "$tree/sub/deep"

check_rc "a tree with links" 0 root_own_tree "$tree"
check "nothing left to the user" "" "$(find "$tree" ! \( -user root -group root \))"
check "folders" "root:root 755 root:root 755 root:root 755" "$(mode "$tree" "$tree/sub" "$tree/sub/deep")"
check "a file" "root:root 644" "$(mode "$tree/sub/deep/file")"
check "an executable, for its owner or its group only, stays one" "root:root 755 root:root 755" "$(mode "$tree/sub/program" "$tree/sub/group program")"
check "the links stay links" "/home/user1/outside /home/user1/folder" "$(readlink "$tree/sub/link") $(readlink "$tree/folder link")"
check "what they lead to keeps its owner and mode" "user1:user1 600 user1:user1 700" "$(mode /home/user1/outside /home/user1/folder)"
check_rc "no such folder" 1 root_own_tree /opt/none
# as chown and chmod do, a folder the admin linked to another disk is changed itself
mkdir /srv/disk
ln -s /srv/disk /opt/linked
chown user1:user1 /srv/disk
check_rc "a linked top folder" 0 root_own_tree /opt/linked
check "is root's" "root:root 755" "$(mode /srv/disk)"

# a process of the user that keeps swapping an entry for a link, from inside: nothing outside the tree changes
rm -rf "$tree"
mkdir -p "$tree/many"
for i in {1..300}; do echo x >"$tree/many/$i"; done
chown -R user1:user1 "$tree"
# shellcheck disable=SC2016 # expanded by the bash it starts
(cd "$tree/many" && exec runuser -u user1 -- bash -c 'while :; do for f in {1..300}; do ln -sfn /home/user1/outside "$f" || exit; done; done' 2>/dev/null) &
sleep 0.2
root_own_tree "$tree" >/dev/null 2>&1
wait
check "a process inside cannot redirect it" "user1:user1 600" "$(mode /home/user1/outside)"
check "and has nothing left there" "" "$(find "$tree" ! -user root)"

exit "$fails"

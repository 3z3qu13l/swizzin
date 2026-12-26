# Server tuning for seeding

swizzin applies the settings that are safe on every server. This page lists the ones it leaves to you, because they depend on your disks, your line or your trackers, and the ones worth skipping.

The values below are for an example seedbox: Debian 13, 2 CPU cores, 4 GB of RAM, a single 1 TB hard disk, rTorrent 0.16.28 with about 20 torrents. Check yours before changing anything: a setting that helps a hard disk can do nothing on an SSD.

## What swizzin already does

New installs get all of them. On an existing server, `box update` adds only the first two; add the others yourself (below).

| Setting | Where | Effect | Added by `box update` |
|---|---|---|---|
| BBR congestion control with the `fq` queue | `/etc/sysctl.d/60-swizzin-bbr.conf` | Keeps uploads fast to distant peers and on lines that lose a few packets. | Yes, once per server, and only while the kernel still uses its default (`cubic`) |
| `kernel.yama.ptrace_scope = 1` | `/etc/sysctl.d/60-swizzin-ptrace.conf` | A security setting, Ubuntu's default: a user cannot take over the programs that run under their account, such as those `box` starts for them. A user debugs a running program (`gdb -p`, `strace -p`) through root. | Yes, while it is 0 and no other file of `/etc/sysctl.d` sets it |
| `pieces.preload.type.set = 1` | `~/.rtorrent.rc` | When a peer starts on a piece, rTorrent asks the kernel to read the rest of it. | No |
| `close_low_diskspace` at 5 GB | `~/.rtorrent.rc` | Stops downloads before the disk fills. Seeding goes on. | No |
| `Restart=always` | `rtorrent@.service` | systemd starts rTorrent again 10 seconds after a crash. | No |
| `pieces.memory.max.set` | `~/.rtorrent.rc` | A quarter of the RAM for each user's rTorrent, from 256 MB to 4 GB, instead of a fixed default that ignores the RAM. | No |
| `pieces.hash.on_completion.set = no` | `~/.rtorrent.rc` | No second full read of each finished download. | No |
| `DefaultLimitNOFILE=500000` | `/etc/systemd/system.conf` | `setup.sh` appends this line, which systemd applies to its services after a reboot: a higher limit of open files and sockets for each service, rTorrent included. | No |

On a server installed before these settings, add the rTorrent lines yourself (1024M is a quarter of 4 GB of RAM; rTorrent reads them at its next restart):

```
pieces.preload.type.set = 1
schedule = low_diskspace,5,60,((close_low_diskspace,5120M))
pieces.hash.on_completion.set = no
pieces.memory.max.set = 1024M
```

For the crash restart, run `systemctl edit rtorrent@` as root and add:

```
[Unit]
StartLimitIntervalSec=300
StartLimitBurst=5

[Service]
Restart=always
RestartSec=10
```

## rTorrent settings

Edit `~/.rtorrent.rc` as the user, then restart rTorrent (torrents pause for a few seconds):

```bash
sudo systemctl restart rtorrent@<user>
```

### Upload slots

An upload slot is a peer rTorrent is sending to at that moment. swizzin sets 100 for all torrents together (`throttle.max_uploads.global.set = 100`), and rTorrent allows 50 per torrent. With many torrents seeding, the global limit of 100 is the one that holds: peers waiting for data stay queued while the line has room.

On a line of 1 Gbit/s or more, raise the global limit:

```
throttle.max_uploads.global.set = 250
```

- **When it helps:** your upload stays well below the line speed while torrents have interested peers.
- **When to leave it:** on a slow line, more slots split the same bandwidth into slower transfers, and peers finish later.

### Preallocate files

```
system.file.allocate.set = 1
```

rTorrent reserves the full size of each file the first time it writes to it, instead of growing it as pieces arrive. It applies to torrents added after the change.

- **Why:** on a hard disk, a file written in random order ends up fragmented, and each later read for seeding costs more disk seeks. On ext4 and XFS, reserving the space takes no time.
- **Test first:** some file systems refuse to reserve space (rclone and other FUSE mounts, some NFS shares), and downloads would then fail. Run this as the user in the download folder; if it prints an error, do not set it:
  ```bash
  fallocate -l 1M ~/torrents/rtorrent/test && rm ~/torrents/rtorrent/test
  ```
- **Trade-off:** the space is taken at once, and the low disk space guard sees it as used. A file set to "don't download" is reserved only when it shares a piece with a file you download.
- **SSD:** no gain, fragmentation costs nothing there.

## Disk

### Reserved blocks (ext4)

ext4 keeps 5 % of a partition for root by default: 46 GB on a 1 TB disk. The example server runs with 1 %:

```bash
findmnt -no SOURCE,FSTYPE /home              # the partition, for example /dev/sda2 ext4
tune2fs -l /dev/sda2 | grep 'Reserved block' # current reserve
tune2fs -m 1 /dev/sda2                       # 1 %, about 9 GB on 1 TB
```

- **Why:** that space goes back to torrents. The change applies at once, without unmounting or rebooting.
- **Risk:** the reserve lets system services keep writing when users fill the disk. rTorrent's 5 GB guard covers the usual case, but keep 1 % on a partition that also holds the system. On a disk used only for data, 0 % is fine.

### `noatime`

Without it, every read for seeding also writes the file's access time. Check the mount options of the partition that holds the torrents:

```bash
findmnt -no OPTIONS /home
```

Most Debian and Ubuntu installs use `relatime`, which already skips most of these writes, so the gain is small and this step is optional. If you add `noatime` to that line in `/etc/fstab`, run `findmnt --verify` before any reboot: a typo in `/etc/fstab` can leave the server stuck in rescue mode, without SSH. Then `mount -o remount /home` (or `/` when `/home` is not a separate partition) applies it.

### Read-ahead on a hard disk

When the kernel reads a file, it also reads the next blocks, betting they come next. The default is 128 KB. Pieces are 256 KB to 16 MB, so on a hard disk serving many peers at once, a larger read-ahead means fewer, longer reads:

```bash
findmnt -no SOURCE /home                 # the device holding the torrents, for example /dev/sda2
cat /sys/block/sda/queue/read_ahead_kb   # current value of that disk
blockdev --setra 2048 /dev/sda           # 1 MB, lost at reboot
```

Set it on the device that holds the file system: with LVM or software RAID, that is `/dev/mapper/…` or `/dev/md0`, not the disks under it. To keep it for plain hard disks, create `/etc/udev/rules.d/60-readahead.rules`, then apply it with `udevadm trigger --action=change --subsystem-match=block`:

```
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/read_ahead_kb}="1024"
```

- **Measure first and after:** `iostat -x 5` shows `%util` for the disk (`apt install sysstat` if it is missing). A disk near 100 % while the line has room is the case this helps.
- **Risk:** blocks read for nothing push useful data out of the page cache. Do not raise it on an SSD.

### Writes flushed in smaller batches

The kernel holds downloaded data in RAM and writes it in batches. By default it starts writing in the background once 10 % of the available memory waits to be written, and makes programs wait at 20 %. On a hard disk, a large batch keeps the disk busy for seconds, and seeding reads wait behind it. Smaller, more frequent batches (64 MB and 256 MB) keep reads flowing:

```bash
grep -r dirty_ /etc/sysctl.conf /etc/sysctl.d/   # another file setting these would override yours
cat > /etc/sysctl.d/61-dirty-bytes.conf << 'EOF'
vm.dirty_background_bytes = 67108864
vm.dirty_bytes = 268435456
EOF
sysctl -p /etc/sysctl.d/61-dirty-bytes.conf
```

- **When it helps:** a hard disk that downloads and seeds at the same time, with several GB of RAM.
- **Trade-off:** downloads write more often, so total disk throughput can drop a little. To undo, delete the file and run `sysctl -w vm.dirty_background_ratio=10 vm.dirty_ratio=20`.

## Firewall and connection tracking

swizzin installs no firewall, but `box install wireguard` adds stateful iptables rules, and so does ufw or any rule that uses `ct state`. The kernel then tracks every connection, peers included, in a table of limited size. When it fills, it drops new connections, and `dmesg` shows `nf_conntrack: table full, dropping packet`.

Check first:

```bash
cat /proc/sys/net/netfilter/nf_conntrack_max   # missing: no tracking, stop here
dmesg | grep 'table full'                      # nothing: the table is big enough, stop here
```

Only if the table fills and the value is below 262144, raise it. The module line loads tracking early at boot, otherwise the setting is skipped before the firewall starts:

```bash
echo nf_conntrack > /etc/modules-load.d/conntrack.conf
echo 'net.netfilter.nf_conntrack_max = 262144' > /etc/sysctl.d/62-conntrack.conf
sysctl -p /etc/sysctl.d/62-conntrack.conf
```

Each entry takes a few hundred bytes of RAM.

## Monitoring

- `vnstat` (installed by swizzin): traffic per day and month, `vnstat -d`.
- `iostat -x 5` (package `sysstat`): disk usage, the first thing to check when seeding is slow.
- `box install netdata`: a dashboard of CPU, RAM, disks and network.

## Common advice to skip on a seedbox

These come up in generic server tuning guides. On the example server they were already right, or they would make seeding worse.

| Advice | Why to skip it |
|---|---|
| TCP buffers of 64 or 128 MB (`net.core.rmem_max`, `tcp_rmem`…) | The kernel already tunes each connection's send buffer up to 4 MB (`tcp_wmem`), enough for about 1.6 Gbit/s to a peer 20 ms away. rTorrent spreads its upload over many peers, and large buffers take RAM from rTorrent's piece cache. Leave `network.send_buffer.size` and `network.receive_buffer.size` at 0 too: a fixed size turns off the kernel's tuning. |
| `vm.swappiness = 10` | Seeding reads come from the page cache, the RAM that holds recently read files. The default of 60 keeps that cache by moving idle program memory to swap. |
| ZRAM | Useful when RAM runs short. A seedbox keeps most of its RAM as cache, which the kernel frees on demand. |
| Changing the I/O scheduler | Debian and Ubuntu already pick `mq-deadline` for hard disks and `none` for NVMe. |
| `LimitNOFILE` or `nofile` limits | `setup.sh` already sets systemd's `DefaultLimitNOFILE=500000` (above), and rTorrent keeps up to 4096 files open. Check with `systemctl show rtorrent@<user> -p LimitNOFILE`. |
| `net.core.somaxconn`, `tcp_tw_reuse`, keepalive timers | They help web servers with thousands of short connections. Peer connections are few and last long. |
| `tuned` profiles | They mostly change CPU power saving and the generic settings above, built for databases and web servers. |

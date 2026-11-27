# Building and flashing the custom firmware

Prerequisites:

* extracted stock rootfs (`unsquashfs mtd5-r0.bin`) — see below
* the prebuilt busybox from `bin/` (or your own build — docs/busybox-build.md)
* squashfs-tools 4.6+ with lzma support (`mksquashfs`)

## 1. Dump and extract stock

From the device, stream every partition out (`cat /dev/mtdblockN`), then:

```
unsquashfs -d rootfs-stock mtd5-r0.bin
```

Note: device nodes need root to extract; they are recreated at pack time anyway.

## 2. Build the modified image

`build/build-rootfs-v2.sh` expects this layout:

```
<workdir>/
  rootfs-stock/       extracted stock squashfs
  build/bin/busybox   static lexra busybox
  build/dev.pf        device node table for mksquashfs -pf
  web/sn.asp            the serial-number page
```

What the script does:

1. copies the stock tree
2. adds `/opt/bb/bin/busybox` plus symlinks in `/bin` for missing applets
   (stock busybox untouched — boot scripts rely on it)
3. installs `/opt/db/dbstart.sh` — one line starting busybox telnetd on :23 —
   and hooks it into `/etc/init.d/rc34` for autostart
4. removes the telnet line from `etc/inetd.conf` (the vendor telnetd is broken
   anyway; now port 23 belongs to busybox telnetd regardless of boot order)
5. replaces `/bin/login` with a passthrough to `/bin/sh`
6. patches `gpon.asp` to make the serial number field editable and installs
   `sn.asp` (a standalone page that actually writes flash — the stock handler
   does not)
7. repacks with `mksquashfs -comp lzma -b 262144` — must match the stock format

## 3. Flash into the inactive bank

Figure out where you are first:

```
nv getenv sw_active     # the bank you RUN on — do NOT write this one
```

Say you are on bank 1: your target is `/dev/mtd5` (rootfs of bank 0).
The write must go to the mtd char device after erasing:

```
# on the ONT:
flash_eraseall /dev/mtd5
# then stream the image in — reverse-push nc is the recommended transport:
/opt/bb/bin/busybox nc -l -p 18081 > /dev/mtd5     # foreground!
# on your relay host:
nc 192.168.1.1 18081 < rootfs-v2.sqsh
```

`tools/ont-flash-final` automates this including verification.

Verify byte-exactness: the partition is exactly 4980736 bytes, so

```
md5sum /dev/mtdblock5
```

must equal the md5 of the image padded with `0xff` to that size. The build
script prints this "padded-md5".

## 4. Trial boot, verify, commit

```
nv setenv sw_tryactive 0     # the bank you just wrote
reboot
# box comes up on trial bank; verify telnet, applets, web UI
nv setenv sw_commit 0        # only if everything checks out
reboot
```

If the trial bank fails to boot or anything is wrong, a plain reboot returns
you to the previously committed bank. Watchdog covers kernel hangs.

## Flashing when there is no SSH and no inbound firewall holes

Everything in this repo works through the single outbound-initiated channel
you already have — the telnet session to the device. The reverse-push flasher
needs no connectivity *towards* your relay host at all. See
docs/access-methods.md for the full discussion.

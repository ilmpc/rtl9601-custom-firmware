# Pitfalls — things that cost real time

## dropbear `-R` generates keys at compile-time paths, ignoring `-r` (upstream bug)

dropbear 2022.83, and as far as we can tell current upstream: with `-R`
(generate hostkeys as needed), when a client connects and a hostkey is missing,
`svr_ensure_hostkey()` in `svr-kex.c` picks the path from the compile-time
constants (`RSA_PRIV_FILENAME` etc., all under `/etc/dropbear/`) — **not** from
the paths you passed with `-r`. On a read-only squashfs rootfs `/etc/dropbear`
does not exist, so the connection dies before auth:

```
Couldn't create new file /etc/dropbear/dropbear_ed25519_host_key.tmp<N>: No such file or directory
Exit before auth
```

Workarounds: pregenerate keys with `dropbearkey` before starting the daemon, or
patch `default_options.h` paths at build time, or symlink `/etc/dropbear` into
a writable filesystem in the image. In this project we eventually dropped
dropbear entirely (passwordless LAN telnet was the actual requirement), but the
toolchain-built dropbear with pregenerated keys does work including pubkey auth.

## dropbear refuses pubkey auth for users with world-writable home dirs

Stock `/var/passwd` on this firmware gives every user `/tmp` (mode 1777) as
home. dropbear's strict permission check then silently rejects
`authorized_keys`. Fix by rewriting the passwd entries or pointing homes at
`mkdir`'d 0700 directories — not needed in the final telnet-only build but it
cost us a debugging round.

## The vendor telnetd is broken beyond repair — by design or accident

`/bin/telnetd` in stock starts (via inetd), accepts the TCP connection, sends
IAC negotiation — and dies. Identical binary works on sister devices. The
surrounding auth chain (`/bin/login`) is part of the breakage. Do not waste
time fixing it: run busybox `telnetd -l /bin/sh` standalone and remove the
telnet service from `inetd.conf` so port 23 is free regardless of startup order.

## tty/pty line length limit ~1023 bytes

Anything line-based you feed into a shell on this box (telnet, probably UART
too) silently truncates longer lines. Discovered when single-line base64 came
out cut at exactly 1023 bytes. Wrap everything at <= 76 chars and keep shell
command lines short.

## Background processes die with the telnet session

Busybox shells propagate SIGHUP. A listener started with `&` dies when the
session exits. Foreground blocking processes (like `nc -l` in fg) keep both the
session and themselves alive — use that instead of fighting it.

## busybox nc deadlock on bidirectional blast

Piping a large file into `nc` while the remote shell echoes everything back
wedged the transfer reproducibly after ~1000 lines. If you script raw nc
sessions, throttle or use one-directional transfers.

## fw4 (OpenWrt >= 22) eats hand-added firewall rules

If your relay is a modern OpenWrt, rules added with `nft add rule` disappear on
any fw4 reload (interface events trigger them). Either use reverse-direction
transfers that need no inbound rules at all (recommended — see
[access-methods.md](access-methods.md)) or bake proper persistent config.

## uClibc 0.9.30.3 vs modern software

* no `ifaddrs.h` — breaks udhcp6, iproute applets, some dropbear configure bits
  (use `--disable-utmp --disable-wtmp --disable-loginfunc --disable-pututline --disable-pututxline`)
* buggy `glob()` — use `CONFIG_ASH_INTERNAL_GLOB` in busybox
* generally: pick software versions from the early-2020s or earlier, static-link
  everything

## flash_eraseall timing

Erasing a 4.75 MiB NOR partition takes 40–70 seconds. Any automation that
assumes instant completion will race. Sequence properly with `&&` on-device,
don't guess timings from outside.

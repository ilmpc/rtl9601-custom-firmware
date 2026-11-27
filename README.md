# GP601R-V2 (RTL9601) custom firmware toolkit

Hacking notes, tooling and a fully working custom firmware build recipe for the
**GP601R-V2 xPON ONT** (Realtek RTL9601, Lexra MIPS big-endian, Luna SDK 1.9.0,
kernel 2.6.30.9, stock firmware V1.9.0-211127). Much of this applies to other
Luna-SDK based RTL960x devices (GPON sticks and ONTs of the same generation).

## What you get

* **Passwordless telnet** on port 23 straight into a root shell (LAN side) —
  no keys, no passwords, no drama
* **Full busybox 1.31.1** statically linked for Lexra (works around the missing
  `lwl/lwr` instructions that kill normal MIPS binaries) — `dd wget nc (incl.
  server mode) telnet telnetd head tail wc less vi od hexdump gzip find xargs
  strings uname id env which sync base64 stty` + fancy features
* **GPON serial number change from the web UI** (`/sn.asp`) — prefilled,
  validated, writes `GPON_SN`+`PON_VENDOR_ID` to flash, one-click reboot
* A safe A/B flashing workflow using the bootloader's built-in trial-boot +
  watchdog fallback mechanism — you basically cannot brick it this way
* Complete documentation of the platform: flash layout, boot logic, the boa
  `formPing6` RCE, cross toolchain setup, and every pitfall we hit

## Repo layout

```
dumps/     stock flash dumps (bootloader, env, kernel, rootfs) of the GP601R-V2
docs/      hardware writeup, toolchain, busybox build notes, pitfalls
build/     firmware build scripts, busybox config, device table, encoders
tools/     on-device access helpers (telnet shell, command runner, flasher)
web/sn.asp the serial-number change page that goes into the firmware image
bin/       prebuilt static busybox 1.31.1 for Lexra (GPL, config included)
```

## Quick start (already have access to the device)

1. Read [docs/hardware.md](docs/hardware.md) — flash layout, A/B banks, how the
   bootloader picks what to boot. Read this first, it is short and it is what
   keeps you unbrickable.
2. Gain initial shell access via the boa `formPing6` RCE — see
   [docs/access-methods.md](docs/access-methods.md).
3. Dump the stock firmware before touching anything.
4. Build the modified rootfs with `build/build-rootfs-v2.sh` (uses the stock
   extracted rootfs as a base), flash it into the *inactive* bank, trial-boot,
   verify, commit — step by step in [docs/building-and-flashing.md](docs/building-and-flashing.md).

## Highlights / why this repo exists

* **The vendor telnetd is deliberately broken** in this firmware — it dies
  silently right after accepting a connection. The fix is not repairing it but
  replacing the whole chain with busybox `telnetd -l /bin/sh` plus removing the
  telnet line from `inetd.conf`.
* **Stock busybox is castrated** (no `dd`, `head`, `wget`, ...) and normal MIPS
  busybox binaries crash with `Illegal instruction` because the Lexra core
  lacks the unaligned load/store instructions. You must build with a Lexra
  toolchain — see [docs/toolchain.md](docs/toolchain.md).
* **dropbear `-R` runtime hostkey generation is broken upstream** (2022.83):
  keys are generated at compile-time paths under `/etc/dropbear/` regardless of
  `-r` flags, which fails on read-only squashfs. Details in
  [docs/pitfalls.md](docs/pitfalls.md) — one of the reasons this build simply
  drops SSH in favour of telnet.
* **The boot watchdog fallback is real and automatic** — `sw_tryactive` boots a
  bank exactly once and falls back to the committed bank if you don't confirm.
  Nothing in userspace auto-commits, so experiment freely.

## Legal / provenance note

The flash dumps in `dumps/` are the original vendor firmware images (Linux
kernel + mostly proprietary userspace) as shipped on this device, plus the
device's bootloader environment. They are provided for interoperability,
research and backup purposes. The kernel is GPL; the vendor never published
corresponding sources, which is why the busybox here was rebuilt from upstream
GPL sources instead. The mtd3 config partition is *not* included: it holds
device-specific credentials and settings.

Everything written for this repo (scripts, docs, sn.asp) is MIT licensed.
busybox is GPLv2; exact `.config` included, built from unmodified upstream
busybox-1.31.1 sources (https://busybox.net/downloads/busybox-1.31.1.tar.bz2).

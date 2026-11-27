# Hardware and flash layout

## Device

* GP601R-V2 xPON ONT
* SoC: Realtek RTL9601 — Lexra core, MIPS **big-endian** (MIPS-I, no `lwl/lwr/swl/swr`)
* RAM: ~23 MiB usable
* Flash: 8 MiB SPI NOR
* Kernel: 2.6.30.9, Luna SDK V1.9.0, big-endian uClibc 0.9.30.3 userland
* Stock firmware: V1.9.0-211127
* Console: UART 115200 8n1 (not needed for anything in this repo)

## Flash map

From the bootloader environment (see `dumps/mtd1-env.bin`, it is plain text):

| partition | offset    | size      | mtd  | content                        |
|-----------|-----------|-----------|------|--------------------------------|
| boot      | 0x000000  | 0x40000   | mtd0 | bootloader                     |
| env       | 0x040000  | 0x2000    | mtd1 | bootloader env (copy 1)        |
| env2      | 0x042000  | 0x2000    | mtd2 | bootloader env (copy 2)        |
| config    | 0x044000  | 0x3c000   | mtd3 | jffs2 config (`/var/config`)   |
| kernel0   | 0x080000  | 0x300000  | mtd4 | uImage, lzma (bank 0 kernel)   |
| rootfs0   | 0x380000  | 0x4c0000  | mtd5 | squashfs (bank 0 rootfs)       |
| kernel1   | 0x840000  | 0x300000  | mtd6 | uImage (bank 1 kernel)         |
| rootfs1   | 0xb40000  | 0x4c0000  | mtd7 | squashfs (bank 1 rootfs)       |

Useful observations:

* In stock both banks are **byte-identical** — one of them is a free playground.
* The rootfs partitions have ~1.7 MiB of slack each (stock squashfs is ~3.1 MiB
  of the 4.75 MiB partition).
* The kernel never needs to be touched — copy it around byte for byte.

## The A/B boot mechanism (this is what keeps you safe)

The bootloader uses three env variables, readable/writable from userspace with
`nv getenv` / `nv setenv`:

* `sw_commit` — the permanent bank (0 or 1). Booted by default.
* `sw_tryactive` — trial boot. If set to a bank number, that bank is booted
  **once** with the watchdog enabled; the variable is then reset to `2`
  (inactive). If the kernel hangs, the watchdog reboots the box and it falls
  back to `sw_commit` automatically.
* `sw_active` — read-only indication of the running bank.

Relevant bootcmd logic from the env dump:

```
bootcmd = if sw_tryactive == 2 then run boot_by_commit else run boot_by_tryactive
boot_by_tryactive = ... setenv sw_tryactive 2 ... bootm <trial kernel>
```

Nothing in stock userspace ever writes `sw_commit`, so trial boots are safe:
worst case you get one reboot back to the committed bank.

The flashing workflow that follows from this:

1. Note which bank you are running on (`nv getenv sw_active`).
2. Write your experimental rootfs into the **other** bank's rootfs partition.
   Never write the bank you are running from.
3. `nv setenv sw_tryactive <other>` then `reboot`.
4. Verify everything works. Only then `nv setenv sw_commit <other>` and reboot.
5. If anything is wrong, just reboot — you are back on the committed bank.

## Rootfs format

* squashfs **4.0 little-endian**, compression = legacy **LZMA** (the pre-XZ
  format), block size 256 KiB
* Modern `unsquashfs`/`mksquashfs` (tested with squashfs-tools 4.7.5) read and
  write it fine. A re-packed unmodified tree round-trips byte-compatible and
  boots — verified.
* Device nodes in `/dev` do not matter much (the boot process mounts tmpfs over
  it) but the build script recreates them anyway from `build/dev.pf`.

## What is broken in stock (and why custom firmware is worth it)

* `telnetd` starts via inetd but **dies silently upon connection** — the vendor
  build is deliberately or accidentally crippled. Same binary works on other
  devices of the family, so the breakage is in the surrounding auth chain.
* busybox is a heavily cut-down build: no `dd`, `head`, `od`, `wget`, ...
* the web UI exposes the GPON serial number read-only, and the handler that
  accepts it does not actually write flash (`flash get GPON_SN` unchanged).
* dropbear in stock is fine-ish for password login but has pubkey auth compiled
  out and uses only legacy crypto.

# Cross toolchain for Lexra

## Why you need it

The RTL9601 Lexra core is MIPS-like but **lacks the `lwl/lwr/swl/swr` unaligned
memory instructions** (Lexra never licensed those patents back in the day).
Normal MIPS binaries — including every prebuilt busybox you can download —
execute those instructions in memcpy/strcpy paths and die instantly with
`Illegal instruction`. Community "static busybox mips" binaries are useless here.

The vendor userland is uClibc **0.9.30.3** big-endian, kernel 2.6.30 — quite old.

## The toolchain

`frederic/rtl819x-toolchain` on GitHub contains the Realtek rsdk toolchain
tarballs. The one that matches this device almost perfectly:

```
rsdk-1.5.5-5281-EB-2.6.30-0.9.30.3-110714
```

* EB = big-endian (there are also EL variants — wrong for this box)
* gcc 4.4.5, uClibc 0.9.30.3 — the exact libc version of the stock firmware
* cross prefix: `rsdk-linux-`

In that repo the tarballs live under `toolchain/`, so once extracted the gcc is at

```
<repo>/toolchain/rsdk-1.5.5-5281-EB-2.6.30-0.9.30.3-110714/bin/rsdk-linux-gcc
```

(watch the doubled `toolchain/` path component — easy to get wrong).

### Host requirements

The toolchain binaries are 32-bit x86. On a modern 64-bit Debian/Ubuntu:

```
dpkg --add-architecture i386
apt-get update
apt-get install libc6:i386 zlib1g:i386 libncurses5:i386
```

### Validate end-to-end before building anything big

```c
/* hello.c */
#include <stdio.h>
int main(void){ puts("hello lexra"); return 0; }
```

```
rsdk-linux-gcc -static -O2 -o hello hello.c
# push to the device, chmod +x, run — should print hello lexra
```

If hello world runs, everything static you build will run.

## What builds cleanly

* **busybox 1.31.1** static — see [busybox-build.md](busybox-build.md), works
  great, this is the backbone of the custom firmware
* **dropbear 2022.83** static — compiles and runs, pubkey auth works
  (but see the `-R` pitfall in [pitfalls.md](pitfalls.md) before relying on it)

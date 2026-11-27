# Building busybox for the device

Version: **busybox 1.31.1**, unmodified upstream sources, static.
Result: ~460 KiB single binary, everything we need in one file.
The exact config is in `build/busybox-1.31.1.config`; the prebuilt binary is in
`bin/busybox-lexra-1.31.1`.

## Recipe

```
tar xf busybox-1.31.1.tar.bz2 && cd busybox-1.31.1
make allnoconfig
# then enable what you need — either menuconfig or editing .config +
# `yes "" | make oldconfig`. See build/busybox-1.31.1.config for a proven set.
export PATH=<toolchain>/bin:$PATH
make -j4 CROSS_COMPILE=rsdk-linux-
```

## Pitfalls (all hit in practice)

* **Start from `allnoconfig`, not `defconfig`.** defconfig enables applets that
  do not compile against uClibc 0.9.30.3 headers (missing `ifaddrs.h`, modern
  netlink bits): notably `udhcp6` and the iproute family. Cherry-picking from
  allnoconfig is much less painful than disabling from defconfig.
* **`CONFIG_ASH_INTERNAL_GLOB=y` is required.** The uClibc 0.9.30 `glob()`
  is buggy and busybox knows it.
* **`CONFIG_NC_SERVER=y` if you ever want `nc -l`.** The client-only default
  gave us a long debugging session — `nc: invalid option -- l` is what missing
  server support looks like.
* Fancy features are off in allnoconfig. You probably want
  `FEATURE_FANCY_HEAD` (`head -c`), `FEATURE_FANCY_TAIL`, `FEATURE_HUMAN_READABLE`,
  the `FEATURE_VI_*` editing set, wget long options, `FEATURE_LS_COLOR`, shell
  line editing (`FEATURE_EDITING`, `FEATURE_TAB_COMPLETION`) — they cost almost
  nothing and are the difference between "toy shell" and "usable shell".
* Add `CONFIG_BASE64` and `CONFIG_STTY` — you will want them for file transfer
  and terminal control.

## Deploying in the firmware image

The build script places busybox at `/opt/bb/bin/busybox` and creates symlinks
in `/bin` for the applets stock busybox lacks. Stock `/bin/busybox` is left in
place untouched — the boot scripts depend on it and there is no reason to risk
the boot path.

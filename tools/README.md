# tools/

Helper scripts as used during the project. They assume this topology — adjust
the variables at the top of each script for yours:

* the ONT is at **192.168.1.1** (its factory default LAN address)
* shell access goes through a relay host (OpenWrt router) that can reach the
  ONT directly; the scripts ssh to `root@192.168.7.5` and run `nc` from there

| script            | purpose                                                   |
|-------------------|-----------------------------------------------------------|
| `ont-telnet`      | interactive passwordless root shell on the ONT            |
| `ont-cmd`         | run one command line on the ONT, print the output         |
| `ont-flash-final` | flash a rootfs image into an inactive bank (reverse-push) |

`ont-flash-final` writes the image into an mtd partition. It does **not** flip
any boot variables — after verifying the md5, do the trial-boot/commit dance
by hand (`nv setenv sw_tryactive`, reboot, verify, `nv setenv sw_commit`).
See docs/hardware.md.

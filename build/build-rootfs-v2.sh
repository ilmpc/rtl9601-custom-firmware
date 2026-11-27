#!/bin/sh
# Build the custom rootfs: passwordless busybox telnetd + full lexra busybox + sn.asp
#
# Expected layout relative to the workdir you run this from:
#   rootfs-stock/          extracted stock squashfs (unsquashfs of a stock dump)
#   build/bin/busybox      static lexra busybox (see bin/ or docs/busybox-build.md)
#   build/dev.pf           device-node table (mksquashfs -pf)
#   web/sn.asp             serial-number page
# Output: build/rootfs-v2.sqsh + prints the padded-md5 to verify after flashing.
set -e
cd "$(dirname "$0")/.."
SRC=rootfs-stock
DST=build/rootfs-v2
IMG=build/rootfs-v2.sqsh

rm -rf "$DST"
rsync -a "$SRC/" "$DST/"

# --- 1. passwordless telnet: busybox telnetd standalone, autostarted ---
mkdir -p "$DST/opt/db"
cat > "$DST/opt/db/dbstart.sh" <<'EOS'
#!/bin/sh
# passwordless LAN telnet via busybox telnetd standalone.
# (inetd.conf telnet line is removed in the image, so port 23 is free
#  regardless of service startup order)
/opt/bb/bin/telnetd -l /bin/sh -p 23 2>/dev/null
EOS
chmod 755 "$DST/opt/db/dbstart.sh"

# --- 1b. drop telnet from inetd.conf (vendor telnetd is broken anyway) ---
if [ -f "$SRC/etc/inetd.conf" ]; then
	grep -v '^telnet' "$SRC/etc/inetd.conf" > "$DST/etc/inetd.conf.new" || true
	if [ -s "$DST/etc/inetd.conf.new" ]; then
		mv "$DST/etc/inetd.conf.new" "$DST/etc/inetd.conf"
	else
		rm -f "$DST/etc/inetd.conf.new" "$DST/etc/inetd.conf"
	fi
fi

# --- 2. full static busybox + symlinks for applets stock lacks ---
mkdir -p "$DST/opt/bb/bin"
cp build/bin/busybox "$DST/opt/bb/bin/busybox"
chmod 755 "$DST/opt/bb/bin/busybox"
for app in dd wget telnet telnetd head tail wc less vi od hexdump gzip gunzip \
	find xargs strings uname id whoami env which sync nc base64 stty; do
	ln -sf /opt/bb/bin/busybox "$DST/bin/$app"
done
ln -sf /opt/bb/bin/busybox "$DST/opt/bb/bin/telnetd"

# --- 3. autostart hook ---
cat >> "$DST/etc/init.d/rc34" <<'EOS'
# custom: passwordless telnet (busybox)
/bin/sh /opt/db/dbstart.sh >/dev/null 2>&1 &
EOS

# --- 4. login passthrough ---
cat > "$DST/bin/login" <<'EOS'
#!/bin/sh
# custom: passwordless LAN login - skip broken auth chain, straight to shell
exec /bin/sh
EOS
chmod 755 "$DST/bin/login"

# --- 5. editable GPON serial in gpon.asp + standalone sn.asp ---
python3 - "$DST/home/httpd/web/gpon.asp" <<'PYEOF'
import sys
p = sys.argv[1]
html = open(p).read()
old = '<td width="70%"><font size=2><% fmgpon_checkWrite("fmgpon_sn"); %></td>'
new = '<td width="70%"><input type="text" name="fmgpon_sn" size="12" maxlength="12" value="<% fmgpon_checkWrite("fmgpon_sn"); %>"> </td>'
if old in html:
    open(p, 'w').write(html.replace(old, new))
    print("gpon.asp patched")
else:
    print("WARN: gpon.asp pattern not found (firmware revision differs?)")
PYEOF
cp web/sn.asp "$DST/home/httpd/web/sn.asp"

# --- 6. /etc/profile: prefer full busybox applets interactively ---
cat > "$DST/etc/profile" <<'EOS'
export PATH=/opt/bb/bin:/bin:/sbin:/usr/bin
EOS

# --- 7. pack — format must match stock: lzma, 256k blocks ---
mksquashfs "$DST" "$IMG" -comp lzma -b 262144 -no-xattrs -noappend -all-root -pf build/dev.pf -quiet
ls -l "$IMG"

python3 - "$IMG" <<'PYEOF'
import sys, hashlib
data = open(sys.argv[1], 'rb').read()
PART = 4980736  # rootfs partition size, see docs/hardware.md
padded = data + b'\xff' * (PART - len(data))
print("image md5       :", hashlib.md5(data).hexdigest())
print("padded-md5      :", hashlib.md5(padded).hexdigest(), " <- compare with md5sum /dev/mtdblockN after flashing")
print("size            :", len(data), "of", PART, "bytes budget")
PYEOF

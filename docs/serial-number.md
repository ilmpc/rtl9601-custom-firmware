# Changing the GPON serial number

## Background

These devices derive their OLT-facing identity from two flash variables in the
bootloader/env area, readable with:

```
flash get GPON_SN          # e.g. ABCD12ABCDEF  (4 vendor chars + 8 hex digits)
flash get PON_VENDOR_ID    # e.g. ABCD
```

The values are read at boot by the OMCI stack. `flash set` writes them
persistently; a reboot is required to apply.

## Why the stock UI does not work

The stock `gpon.asp` page shows the serial read-only. Even though the boa form
handler accepts a posted value, it writes only the mib/config database — the
hw-flash variable read at boot never changes. Verified empirically: POST
"successfully" returns and `flash get GPON_SN` stays the same.

## The fix: web/sn.asp

`web/sn.asp` is a self-contained page added to `/home/httpd/web/` in the image.
It:

* prefills the current serial using the same server-side asp primitive the
  stock page uses (`<% fmgpon_checkWrite("fmgpon_sn"); %>` — yes, asp eval
  works in added pages too)
* validates the format client-side: 4 vendor chars + 8 hex digits
* writes through the `formPing6` channel with XHR — the same boa endpoint used
  for the RCE in docs/access-methods.md, here used as a legitimate feature:
  `flash set GPON_SN <sn>; flash set PON_VENDOR_ID <vid>`
* offers a reboot button (POSTs to the stock reboot form)

Reachable at `http://<ont>/sn.asp` behind the normal admin login.

## Verifying manually

```
flash get GPON_SN
flash set GPON_SN ABCD12ABCDEF
flash set PON_VENDOR_ID ABCD
flash get GPON_SN      # confirm
reboot                 # apply
```

Warning: changing the SN changes how the OLT sees the device. On a live line
the ONT will re-register (or fail to, if the ISP whitelists serials). The write
itself does not disrupt the running session — the new value applies at reboot.

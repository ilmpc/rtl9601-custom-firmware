<html>
<head>
<meta http-equiv="Content-Type" content="text/html" charset="utf-8">
<title>GPON Serial Number</title>
<style>
body { font-family: sans-serif; margin: 24px; }
input { font-size: 14px; padding: 4px; }
.msg { margin-top: 12px; padding: 8px; display: none; }
.ok { background: #dfd; border: 1px solid #8c8; display: block; }
.err { background: #fdd; border: 1px solid #c88; display: block; }
</style>
</head>
<body>
<h2>GPON Serial Number</h2>
<p>Current (boot-time) SN is read from hw flash. Format: 4 vendor chars + 8 hex digits, e.g. <tt>ABCD12ABCDEF</tt>.</p>
<form id="snform">
<table>
<tr><td>GPON SN:</td><td><input id="sn" size="14" maxlength="12" value="<% fmgpon_checkWrite("fmgpon_sn"); %>"></td></tr>
<tr><td></td><td><input type="submit" value="Write to flash"></td></tr>
</table>
</form>
<div class="msg" id="msg"></div>
<p id="rb" style="display:none"><button onclick="doreboot()">Reboot now</button></p>
<script>
function hex2asc(h) {
  // unused placeholder
  return h;
}
function show(cls, text) {
  var m = document.getElementById('msg');
  m.className = 'msg ' + cls;
  m.innerHTML = text;
}
document.getElementById('snform').onsubmit = function() {
  var sn = document.getElementById('sn').value.toUpperCase().replace(/\s/g,'');
  if (!/^[A-Z0-9]{4}[0-9A-F]{8}$/.test(sn)) {
    show('err', 'Bad format: need 4 vendor chars + 8 hex digits (12 total)');
    return false;
  }
  var vid = sn.substr(0, 4);
  var cmd = '|(flash set GPON_SN ' + sn + '; flash set PON_VENDOR_ID ' + vid + '; echo SNWRITTEN) 1>&2';
  var body = 'pingAddr=' + encodeURIComponent(cmd);
  var xhr = new XMLHttpRequest();
  xhr.open('POST', '/boaform/formPing6', true);
  xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
  xhr.onreadystatechange = function() {
    if (xhr.readyState == 4) {
      if (xhr.responseText.indexOf('SNWRITTEN') >= 0) {
        show('ok', 'Written: GPON_SN=' + sn + ' PON_VENDOR_ID=' + vid + '. <b>Reboot required</b> to apply.');
        document.getElementById('rb').style.display = 'block';
      } else {
        show('err', 'Write probably failed (no confirmation in response). Retry or check via SSH: flash get GPON_SN');
      }
    }
  };
  xhr.send(body);
  show('ok', 'Writing...');
  return false;
};
function doreboot() {
  var xhr = new XMLHttpRequest();
  xhr.open('POST', '/boaform/formReboot', true);
  xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
  xhr.send('reboot=Reboot&submit-url=%2Fadmin%2Freboot.asp');
  show('ok', 'Rebooting... wait ~60s');
}
</script>
</body>
</html>

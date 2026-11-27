#!/usr/bin/env python3
# Encode binary file as shell printf-append lines for telnet transport.
import sys
inp, outp = sys.argv[1], sys.argv[2]
CHUNK = 200  # bytes per line -> ~800 chars, under tty line limit
data = open(inp, 'rb').read()
with open(outp, 'w') as f:
    f.write("> /tmp/payload.bin\n")
    for i in range(0, len(data), CHUNK):
        hexs = ''.join('\\x%02x' % b for b in data[i:i+CHUNK])
        f.write("printf '%s' >> /tmp/payload.bin\n" % hexs)
print("encoded %d bytes into %d lines" % (len(data), (len(data)+CHUNK-1)//CHUNK))

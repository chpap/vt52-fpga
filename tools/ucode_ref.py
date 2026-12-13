#!/usr/bin/env python3
"""Build the combined 1K x 8 microcode image (high nibble << 4 | low nibble), as MAME
loads it, for the PROM testbench.  Usage: ucode_ref.py ROMS_DIR OUT_HEX"""
import sys, os
d, out = sys.argv[1], sys.argv[2]
rd = lambda n: [int(l, 16) for l in open(os.path.join(d, n))]
lo = rd("23-124a9.hex") + rd("23-126a9.hex")
hi = rd("23-125a9.hex") + rd("23-127a9.hex")
open(out, "w").writelines("%02x\n" % ((h << 4) | l) for h, l in zip(hi, lo))

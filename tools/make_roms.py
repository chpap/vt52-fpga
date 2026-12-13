#!/usr/bin/env python3
"""Convert the VT52 ROM dumps into $readmemh files under roms/.

Sources (not stored in this repository):
  microcode: Intel-HEX files 124A9.HEX .. 127A9.HEX from
             https://github.com/larsbrinkhoff/terminal-simulator (vt52/rom/)
  chargen:   octal dump data/vt52rom.dat from https://github.com/fritzm/vt52 (MIT)
             That dump has 0 for a lit dot, i.e. the dot pattern as it leaves the
             7404 inverters of the character generator board (CD0-CD6). The 2608
             itself holds the inverse (MAME's chargen_r inverts its dump for the
             same reason), so 23-002b4.hex is written as the chip's contents:
             1 = lit dot, D7 = 0 (unused on the VT52).
Usage: python3 tools/make_roms.py MICROCODE_DIR CHARGEN_DAT OUT_DIR
"""
import sys, os, zlib

MAME_CRC = {"124A9": 0x3f5f3b92, "125A9": 0xb2a670c9, "126A9": 0x4883a600, "127A9": 0x56c1c0d6}

def load_ihex(fn):
    mem = {}
    for line in open(fn):
        line = line.strip()
        if not line.startswith(":"):
            continue
        b = bytes.fromhex(line[1:])
        n, addr, typ = b[0], (b[1] << 8) | b[2], b[3]
        if typ == 0:
            for i in range(n):
                mem[addr + i] = b[4 + i]
    return bytes(mem.get(i, 0) for i in range(max(mem) + 1))

def main(mdir, cgdat, out):
    os.makedirs(out, exist_ok=True)
    for part, crc in MAME_CRC.items():
        data = load_ihex(os.path.join(mdir, part + ".HEX"))
        got = zlib.crc32(data)
        status = "ok" if got == crc else "MISMATCH"
        print(f"23-{part}: {len(data)} nibbles, crc32 {got:08x} ({status} vs MAME)")
        with open(os.path.join(out, f"23-{part.lower()}.hex"), "w") as f:
            f.writelines(f"{v & 0xF:x}\n" for v in data)
    cg = [int(x, 8) for x in open(cgdat).read().split()]
    print(f"chargen: {len(cg)} bytes (7-bit dump, inverted to the 2608's contents)")
    with open(os.path.join(out, "23-002b4.hex"), "w") as f:
        f.writelines(f"{~v & 0x7F:02x}\n" for v in cg)

if __name__ == "__main__":
    main(*sys.argv[1:4])

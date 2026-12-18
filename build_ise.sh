#!/bin/sh
# build_ise.sh -- build the VT52 for a Spartan-3 family FPGA with Xilinx ISE
# (14.7, the last ISE; WebPACK covers the XC3S200A). ISE runs on Linux and
# Windows only, so on a Mac run this in a Linux VM.
#
#   ./build_ise.sh                 Olimex MOD-VGA, XC3S200A-4VQ100
#   ./build_ise.sh mod_vga         the same
#
# Steps: XST (synthesis) -> NGDBuild -> MAP -> PAR -> TRCE (timing report)
# -> BitGen (.bit) -> PROMGen (.mcs for the board's SPI flash).
# Everything goes to build/ise/<board>/. Reports to read afterwards:
#   <board>.syr   synthesis      <board>_map.mrp  utilisation (MAP)
#   <board>.par   place & route  <board>.twr      timing
#
# Load into the FPGA (lost at power off), with a JTAG cable on the board's
# JTAG header:  impact -batch build/ise/<board>/impact_jtag.cmd
# Or write the SPI flash (AT45DB041D) through iMPACT, using the .mcs file
# (iMPACT: Boundary Scan, add the XC3S200A, "Add SPI/BPI Flash", AT45DB041D).
#
# Environment:
#   XILINX_SETTINGS  ISE settings script, sourced if xst is not on PATH
#                    (default /opt/Xilinx/14.7/ISE_DS/settings64.sh)
#   ISE_OPTS_MAP, ISE_OPTS_PAR   extra options for map / par
set -e

here=$(cd "$(dirname "$0")" && pwd)
cd "$here"

board=${1:-mod_vga}
case "$board" in
  mod_vga)
    part=xc3s200a-4-vq100
    top=mod_vga
    flash_kb=512                      # AT45DB041D, 4 Mbit
    ;;
  *)
    echo "build_ise.sh: unknown board '$board' (known: mod_vga)" >&2
    exit 1
    ;;
esac
bdir=boards/$board
out=build/ise/$board

# ---------------------------------------------------------------- ISE tools
if ! command -v xst >/dev/null 2>&1; then
  settings=${XILINX_SETTINGS:-/opt/Xilinx/14.7/ISE_DS/settings64.sh}
  if [ -f "$settings" ]; then
    # shellcheck disable=SC1090
    . "$settings" >/dev/null
  fi
fi
for t in xst ngdbuild map par trce bitgen promgen; do
  command -v $t >/dev/null 2>&1 || {
    echo "build_ise.sh: $t not found; set XILINX_SETTINGS to ISE's settings64.sh" >&2
    exit 1
  }
done

# ---------------------------------------------------------------- ROM images
if [ ! -f roms/23-124a9.hex ] || [ ! -f roms/23-002b4.hex ]; then
  ./tools/fetch_roms.sh
fi

# ---------------------------------------------------------------- sources
# The same set as the Makefile's SYN_RTL: the synchronous top and sheets, the
# sync twins of the counters and flip-flops, and the combinational chip models.
ttl_seq="sn74161 sn74164 sn74175 sn74193 sn7474 sn7490 sn7493 sn7495 sn74107 sn74121"
srcs="rtl/vt52_sync.v $(ls rtl/sync/*.v rtl/video/*.v) rtl/mem/prom.v rtl/boards/chargen.v rtl/uart/tr1402_sync.v"
for f in rtl/ttl/*.v rtl/ttl/extra/*.v; do
  skip=0
  for c in $ttl_seq; do
    [ "$(basename "$f" .v)" = "$c" ] && skip=1
  done
  [ $skip = 0 ] && srcs="$srcs $f"
done
srcs="$srcs $(ls $bdir/*.v)"

mkdir -p "$out/xst/tmp"
prj=$out/$board.prj
: > "$prj"
for f in $srcs; do
  echo "verilog work \"$here/$f\"" >> "$prj"
done

# XST runs in the repo root, so the board top's ROM paths (roms/...) resolve.
cat > "$out/$board.xst" <<EOF
set -tmpdir "$out/xst/tmp"
set -xsthdpdir "$out/xst"
run
-ifn $prj
-ifmt mixed
-ofn $out/$board.ngc
-ofmt NGC
-p $part
-top $top
-vlgincdir {"$here/rtl/kb"}
-opt_mode Speed
-opt_level 1
-keep_hierarchy No
-ram_extract Yes
-ram_style Auto
-rom_extract Yes
-rom_style Auto
-iobuf Yes
-equivalent_register_removal Yes
EOF

echo "== XST"
xst -intstyle silent -ifn "$out/$board.xst" -ofn "$out/$board.syr"

echo "== NGDBuild"
ngdbuild -intstyle silent -dd "$out/ngo" -nt timestamp -uc "$bdir/$board.ucf" \
  -p $part "$out/$board.ngc" "$out/$board.ngd"

echo "== MAP"
# shellcheck disable=SC2086
map -intstyle silent -w -p $part -cm area -ir off -pr off $ISE_OPTS_MAP \
  -o "$out/${board}_map.ncd" "$out/$board.ngd" "$out/$board.pcf"

echo "== PAR"
# shellcheck disable=SC2086
par -intstyle silent -w -ol high $ISE_OPTS_PAR \
  "$out/${board}_map.ncd" "$out/$board.ncd" "$out/$board.pcf"

echo "== TRCE"
trce -intstyle silent -v 3 -s 4 -n 3 -fastpaths -xml "$out/$board.twx" \
  "$out/$board.ncd" -o "$out/$board.twr" "$out/$board.pcf"

echo "== BitGen"
# CCLK is the startup clock for SPI flash configuration; unused pins (SRAM, SDRAM, flash) are pulled up.
bitgen -intstyle silent -w -g StartUpClk:CClk -g UnusedPin:Pullup -g DONE_cycle:4 \
  -g GTS_cycle:5 -g GWE_cycle:6 \
  "$out/$board.ncd" "$out/$board.bit" "$out/$board.pcf"

echo "== PROMGen"
promgen -w -p mcs -spi -s $flash_kb -u 0 "$out/$board.bit" -o "$out/$board.mcs" >/dev/null

# iMPACT batch file: load the .bit over JTAG
cat > "$out/impact_jtag.cmd" <<EOF
setMode -bscan
setCable -port auto
identify
assignFile -p 1 -file "$here/$out/$board.bit"
program -p 1
quit
EOF

grep -A12 "Design Summary" "$out/${board}_map.mrp" 2>/dev/null | sed -n '1,14p' || true
grep -E "timing errors|All constraints were met|Score" "$out/$board.twr" 2>/dev/null | head -3 || true
echo "Done: $out/$board.bit and $out/$board.mcs"

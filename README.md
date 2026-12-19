# VT52 in Verilog: IC library

Verilog models of every logic IC on the DEC VT52 boards, so the terminal can later be rebuilt
chip by chip from the MP00035 schematics. See [doc/ic-bom.md](doc/ic-bom.md) for the bill of
ICs (113 logic ICs: type, count per board, reference designators) and which model covers each.

## Two styles

* `rtl/ttl`, `rtl/mem`, `rtl/uart`, `rtl/misc`: **asynchronous** models. Each chip behaves like
  the real part: gates are continuous assigns, flip-flops and counters trigger on the edges of
  their own clock pins (the 7493 even ripples stage by stage), clears and loads are level
  sensitive, and every output has a `TPD` delay parameter (typical data-sheet values; set it
  to 0 for zero-delay simulation). Async control inputs ignore pulses shorter than `TGLITCH`
  (1 ns), like real TTL ignores zero-width hazards. Simulation only.
* `rtl/sync`: **synchronous twins** of the clocked parts. Same ports plus one system `CLK`;
  each part detects edges on its own clock pins. Use these for an FPGA. See
  `rtl/sync/README.md` for the clock-rate rule.

Port names follow the TI data sheets (gate number moved to the end: 1A -> `A1`); active-low
pins end in `_N`. Each file's header gives the DIP pinout.

## Running the tests

```
make            # needs Icarus Verilog 11+ and python3
```

`make` fetches the public ROM dumps on first use (`tools/fetch_roms.sh`; microcode from
larsbrinkhoff/terminal-simulator, character ROM from fritzm/vt52) and converts them into
`roms/*.hex`, which are not committed. The microcode dumps match MAME's CRCs.

| Testbench | What it checks |
|---|---|
| tb_gates | Every gate package, exhaustively, including open-collector parts with pull-ups |
| tb_msi_comb | 7442, 7485 (incl. cascade inputs), 74150/151/153/155/157, 8242 wired-AND, exhaustively |
| tb_counters | 7490, 7493 (ripple states), 74161, 74164, 74175, 74193, 7495, 7474 |
| tb_memory | The four microcode PROMs wired as on RUT sheet 4 vs the 1 KB image; 2608 char ROM; 1K x 7 of 2102s |
| tb_uart | Two 1402 UARTs back to back with clocks 1% apart: 8N2, 7E1, DAV reset, overrun (ay51013.v) |
| tb_tr1402 | The TR1402 used on RUT2 (tr1402.v, ported from TR1602.vhd in vt100-fpga) and its sync twin: 8N2, back-to-back characters, 7E1, 8O1, DR reset, overrun, framing error; the sync transmitter must follow the async one edge for edge |
| tb_sync_equiv | Each async model next to its sync twin, 20,000 random pin steps, outputs must match |
| tb_rut1..3, tb_dp1 | One schematic sheet each (rtl/boards) |
| tb_vt52 | The whole machine (RUT1-3, DP1-3) running the real microcode for 60 ms, checked instruction by instruction against a reference model written from MAME's vt50.cpp: PC, AC, X, Y, B, mode, every RAM write and every memory buffer load |
| tb_vga | vt52_sync through the VGA line doubler: 30.72 kHz / 60 Hz timing, every VT52 line shown twice |
| tb_vt52_sync, tb_vt52_sync_alt, tb_vt52_sync_bram | vt52_sync (one clock; _bram with BRAM = 1) next to vt52 (async): instruction and RAM write streams, scan lines, video dots, baud clocks |
| tb_chargen | Character generator board (page 42) alone against the ROM, then in the whole machine with text in the screen RAM: every character load is followed dot by dot on VID Z H. Writes one frame to `build/screen.pbm` (see [doc/chargen-screen.png](doc/chargen-screen.png)) |
| tb_kb | Keyboard sheet kb.v and kb_sync.v from a PS/2 keyboard model: all 84 mapped PC keys close the VT52 switch MAME's vt52.cpp puts them at; left/right Shift and Ctrl, Caps Lock latching, BREAK, Pause, AA |
| tb_typing | "Hi, VT52" typed on the PS/2 keyboard shows on the screen of vt52 and vt52_sync (off-line, the UART loops back): keyboard, microcode scan, UART, RAM, character generator |
| tb_serial | "Hello, VT52!" sent at 9600 baud, 7E1, into REC DATA H of vt52 and vt52_sync (S1 = 3 on-line, S2 = G): both show it on the screen, through the UART, the microcode and the character generator. Writes `build/serial.pbm` (see [doc/serial-screen.png](doc/serial-screen.png)) |

## Olimex MOD-VGA (Spartan-3A XC3S200A) with Xilinx ISE

```
./build_ise.sh          # ISE 14.7 (Linux/Windows); XILINX_SETTINGS=<ISE_DS/settings64.sh>
```

XST, NGDBuild, MAP, PAR, TRCE, BitGen and PROMGen into `build/ise/mod_vga/` (`.bit` for
JTAG, `.mcs` for the AT45DB041D SPI flash). The board top `boards/mod_vga` takes the
25 MHz oscillator through a DCM (27.632 MHz); its PS/2 connector is wired to the Arduino
header only, so PS/2 and the 3.3 V serial line use the SPI/UEXT pins (see `mod_vga.v`).

Fit: the board top sets vt52_sync's `BRAM = 1`. The microcode and character ROMs then
read through a register on CLK (one CLK, 36 ns, in place of the parts' own access time)
and sit in block RAM, and each page's seven 2102s become one 1K x 7 memory. A yosys run
for the XC3S200A (`synth_xilinx -family xc3sa`) gives about 1300 of the 3584 LUT4s and
8 of the 16 block RAMs, against about 3500 LUTs (over the MUXF5 limit) and 15 block RAMs
with `BRAM = 0`. tb_vt52_sync_bram checks `BRAM = 1` against the asynchronous model.

## Layout

```
rtl/ttl/        TTL parts used on the VT52 (rtl/ttl/extra: other common 74xx, not on the VT52)
rtl/mem/        2102 RAM, generic PROM/ROM (6306 microcode PROMs, 2608 char ROM)
rtl/uart/       TR1402A UART (tr1402.v, used on RUT2; tr1402_sync.v; ay51013.v, an older model of the same chip; tr1402_stub.v)
rtl/misc/       13.824 MHz oscillator, MC1488/MC1489 RS-232 driver and receiver (logic level)
rtl/sync/       synchronous twins
rtl/video/      VGA line doubler (FPGA)
rtl/kb/         keyboard includes: PS/2 key map and decoder, the matrix chips (kb.v, kb_sync.v)
tb/             testbenches
tools/          gate generator, ROM fetch/convert
doc/            bill of ICs and the raw per-sheet reading notes
```

## Status

Every board is now modelled: the RUT board (rut1-3), DP sheets DP1-DP3, the character
generator board (chargen) and the keyboard (kb, with a PS/2 keyboard standing in for the key
switches) are wired in `rtl/boards` and `rtl/vt52.v` / `rtl/vt52_sync.v`.

Keyboard note: with `KB = 0` (tb_vt52, tb_vt52_sync), `KEY_UP_H` is a port. A real idle
keyboard reads "down" only at address 000 (jumper W4, the firmware's end-of-scan marker);
tied to 1, the firmware stops in its keyboard scan at PC 0304 after about 30 ms and the
display stays dark. With `KB = 1` (default) the keyboard sheet does this; pull its PS/2
lines up when nothing drives them. The firmware takes about 60 ms after reset before it reads the UART.

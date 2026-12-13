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
| tb_uart | Two 1402 UARTs back to back with clocks 1% apart: 8N2, 7E1, DAV reset, overrun |
| tb_sync_equiv | Each async model next to its sync twin, 20,000 random pin steps, outputs must match |
| tb_rut1..3, tb_dp1 | One schematic sheet each (rtl/boards) |
| tb_vt52 | The whole machine (RUT1-3, DP1-3) running the real microcode for 60 ms, checked instruction by instruction against a reference model written from MAME's vt50.cpp: PC, AC, X, Y, B, mode, every RAM write and every memory buffer load |
| tb_vga | vt52_sync through the VGA line doubler: 30.72 kHz / 60 Hz timing, every VT52 line shown twice |
| tb_vt52_sync, tb_vt52_sync_alt | vt52_sync (one clock) next to vt52 (async): instruction and RAM write streams, scan lines, video dots, baud clocks |

## Layout

```
rtl/ttl/        TTL parts used on the VT52 (rtl/ttl/extra: other common 74xx, not on the VT52)
rtl/mem/        2102 RAM, generic PROM/ROM (6306 microcode PROMs, 2608 char ROM)
rtl/uart/       TR1402A / AY-5-1013 UART
rtl/misc/       13.824 MHz oscillator, MC1488/MC1489 RS-232 driver and receiver (logic level)
rtl/sync/       synchronous twins
rtl/video/      VGA line doubler (FPGA)
tb/             testbenches
tools/          gate generator, ROM fetch/convert
doc/            bill of ICs and the raw per-sheet reading notes
```

## Not done yet

* A synchronous twin of the UART (the async model is clocked only by its own TCP/RCP pins).
* The keyboard and the character generator board. The RUT board
  (rut1-3) and DP sheets DP1-DP3 are wired in `rtl/boards` and `rtl/vt52.v` / `rtl/vt52_sync.v`.

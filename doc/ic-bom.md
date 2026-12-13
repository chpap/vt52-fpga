# VT52 bill of ICs

Read from the field maintenance print set MP00035 (logic sheets of the RUT and DP boards,
keyboard, character generator and EIA adapter), cross-checked against each sheet's
"IC pin locations" table and the maintenance manual's Appendix A. Every reference
designator E1 to E46 on the RUT board and E1 to E52 on the DP board was found.

## Summary by type

| Type | Function | RUT | DP | KBD | CG | EIA | Total | Verilog model |
|---|---|---:|---:|---:|---:|---:|---:|---|
| 7400 | Quad 2-in NAND | 9 | 10 |  |  |  | 19 | rtl/ttl/sn7400.v |
| 7402 | Quad 2-in NOR | 3 | 1 |  |  |  | 4 | rtl/ttl/sn7402.v |
| 7404 | Hex inverter | 1 |  |  | 2 |  | 3 | rtl/ttl/sn7404.v |
| 7406 | Hex inverter, open-collector 30 V |  | 1 |  |  |  | 1 | rtl/ttl/sn7406.v |
| 74H10 | Triple 3-in NAND (high speed) | 1 | 2 |  |  |  | 3 | rtl/ttl/sn74h10.v |
| 74H11 | Triple 3-in AND (high speed) | 1 | 2 |  |  |  | 3 | rtl/ttl/sn74h11.v |
| 7430 | 8-in NAND | 1 |  | 10 |  |  | 11 | rtl/ttl/sn7430.v |
| 74H50 | Dual 2-wide AND-OR-INVERT (high speed) | 1 | 1 |  |  |  | 2 | rtl/ttl/sn74h50.v |
| 7442 | BCD-to-decimal decoder |  | 3 | 1 |  |  | 4 | rtl/ttl/sn7442.v |
| 7474 | Dual D flip-flop | 3 | 2 |  |  |  | 5 | rtl/ttl/sn7474.v, rtl/sync/sn7474_sync.v |
| 7485 | 4-bit magnitude comparator |  | 2 |  |  |  | 2 | rtl/ttl/sn7485.v |
| 7490 | Decade counter | 1 |  |  |  |  | 1 | rtl/ttl/sn7490.v, rtl/sync/sn7490_sync.v |
| 7493 | 4-bit ripple counter | 2 |  |  |  |  | 2 | rtl/ttl/sn7493.v, rtl/sync/sn7493_sync.v |
| 7495 | 4-bit shift register | 2 | 4 |  |  |  | 6 | rtl/ttl/sn7495.v, rtl/sync/sn7495_sync.v |
| 74150 | 16-to-1 mux |  | 1 | 1 |  |  | 2 | rtl/ttl/sn74150.v |
| 74153 | Dual 4-to-1 mux | 4 |  |  |  |  | 4 | rtl/ttl/sn74153.v |
| 74155 | Dual 2-to-4 decoder |  | 1 |  |  |  | 1 | rtl/ttl/sn74155.v |
| 74157 | Quad 2-to-1 mux |  | 1 |  |  |  | 1 | rtl/ttl/sn74157.v |
| 74161 | Sync 4-bit counter | 6 |  |  |  |  | 6 | rtl/ttl/sn74161.v, rtl/sync/sn74161_sync.v |
| 74164 | 8-bit SIPO shift register | 1 |  |  |  |  | 1 | rtl/ttl/sn74164.v, rtl/sync/sn74164_sync.v |
| 74175 | Quad D flip-flop |  |  | 2 |  |  | 2 | rtl/ttl/sn74175.v, rtl/sync/sn74175_sync.v |
| 74193 | Up/down 4-bit counter |  | 5 |  |  |  | 5 | rtl/ttl/sn74193.v, rtl/sync/sn74193_sync.v |
| 8242 | 4-bit equality comparator, open-collector |  | 2 |  |  |  | 2 | rtl/ttl/dm8242.v |
| 2102 | 1K x 1 static RAM |  | 14 |  |  |  | 14 | rtl/mem/i2102.v, rtl/sync/i2102_sync.v |
| PROM | Microcode PROM 512 x 4 (6306A class) | 4 |  |  |  |  | 4 | rtl/mem/prom.v |
| 2608 | 1K x 8 mask ROM (char gen 23-002B4) |  |  |  | 1 |  | 1 | rtl/mem/prom.v |
| 1402 | UART (TR1402A / AY-5-1013) | 1 |  |  |  |  | 1 | rtl/uart/tr1402.v (sync: tr1402_sync.v); also ay51013.v |
| 1488 | RS-232 driver |  |  |  |  | 1 | 1 | rtl/misc/mc1488.v |
| 1489 | RS-232 receiver |  |  |  |  | 1 | 1 | rtl/misc/mc1489.v |
| OSC | 13.824 MHz crystal oscillator module | 1 |  |  |  |  | 1 | rtl/misc/osc.v |
| **Total** | | 42 | 52 | 14 | 3 | 2 | **113** | |

Not counted above (analog, no logic model): the 20 mA current-loop adapter (two optocouplers and
discrete transistors), and the monitor's DEC 741 and LM301 op-amps. Four more PROM sockets on the
RUT board (E17, E23, E33, E43) take 256 x 4 parts and are empty when the 512 x 4 set is fitted.
The keyboard's two 74175s and the DP board's page-2 RAMs (E39 to E45) are variant-dependent:
the 74175s are fitted only on VT61/VT62 keyboards, and the page-2 RAMs are deleted on the VT51.

## RUT: ROM, UART and timing (5411743)

| Ref | Type | Notes |
|---|---|---|
| E1 | OSC | 13.824MHz crystal oscillator module |
| E2 | 74164 |  |
| E3 | 7430 |  |
| E4 | 7404 |  |
| E5 | 74161 |  |
| E6 | 7402 |  |
| E7 | 74161 |  |
| E8 | 7400 | (gate 1-3 drawn as inverter; label looks like 7402, sheet 2 says 7400) |
| E9 | 7400 |  |
| E10 | 7402 |  |
| E11 | 7493 |  |
| E12 | 7400 |  |
| E13 | 7493 |  |
| E14 | 74H10 |  |
| E15 | 7400 |  |
| E16 | 7400 |  |
| E17 | PROM | socket 256x4 page 4 (unused with 512x4 set) |
| E18 | 7490 |  |
| E19 | 7402 |  |
| E20 | 7474 |  |
| E21 | PROM | 512x4 (pages 3&4) 23-127A9 high nibble (6306A class) |
| E22 | 7474 | (flag test FF) |
| E23 | PROM | socket 256x4 page 2 (unused with 512x4 set) |
| E24 | 74153 |  |
| E25 | 74H11 |  |
| E26 | PROM | 512x4 (pages 1&2) 23-125A9 high nibble |
| E27 | 74161 |  |
| E28 | 74153 |  |
| E29 | PROM | 512x4 (pages 1&2) 23-124A9 low nibble |
| E30 | 7400 |  |
| E31 | 74H50 |  |
| E32 | 74153 |  |
| E33 | PROM | socket 256x4 page 2 (unused with 512x4 set) |
| E34 | 7400 |  |
| E35 | 7400 |  |
| E36 | 74153 |  |
| E37 | PROM | 512x4 (pages 3&4) 23-126A9 low nibble |
| E38 | 74161 | (PC 4-7) |
| E39 | 7400 |  |
| E40 | 7495 | (B register low) |
| E41 | 7495 | (B register high) |
| E42 | 7474 | (PC 8-9 page FFs) |
| E43 | PROM | socket 256x4 page 4 (unused with 512x4 set) |
| E44 | 1402 | UART (TR1402A / AY-5-1013) |
| E45 | 74161 | (PC 0-3) |
| E46 | 74161 | (PC load / ... D0-3) |

## DP: Data paths, memory and decoders (5411745)

| Ref | Type | Notes |
|---|---|---|
| E1 | 7442 | (E decoder) |
| E2 | 7495 | (video shift register) |
| E3 | 7495 | (video shift register) |
| E4 | 7442 | (F decoder) |
| E5 | 7400 |  |
| E6 | 74H11 |  |
| E7 | 74155 | (G decoder) |
| E8 | 74150 | (flag select) |
| E9 | 7400 |  |
| E10 | 7402 |  |
| E11 | 7400 |  |
| E12 | 7400 |  |
| E13 | 7474 | (write F/F, bell F/F) |
| E14 | 74H10 |  |
| E15 | 7400 |  |
| E16 | 7400 |  |
| E17 | 7442 | (Q decoder) |
| E18 | 7400 |  |
| E19 | 7400 |  |
| E20 | 7400 |  |
| E21 | 74H10 |  |
| E22 | 7406 | (ROM bus OC drivers A,E,F,G,H; bell driver) |
| E23 | 7400 |  |
| E24 | 74H11 |  |
| E25 | 7474 |  |
| E26 | 7495 | (memory buffer, DO0-2 + cursor) |
| E27 | 74193 | (X reg low) |
| E28 | 8242 |  |
| E29 | 7485 | (AC vs RAM compare low) |
| E30 | 74193 | (AC low) |
| E31 | 74193 | (Y reg) |
| E32 | 74H50 |  |
| E33 | 7495 | (memory buffer, DO3-6) |
| E34 | 74193 | (X reg high) |
| E35 | 8242 |  |
| E36 | 7485 | (compare high) |
| E37 | 74193 | (AC high) |
| E38 | 74157 | (RAM address mux) |
| E39 | 2102 | (page 2 RAM, deleted for VT51) |
| E40 | 2102 | (page 2 RAM, deleted for VT51) |
| E41 | 2102 | (page 2 RAM, deleted for VT51) |
| E42 | 2102 | (page 2 RAM, deleted for VT51) |
| E43 | 2102 | (page 2 RAM, deleted for VT51) |
| E44 | 2102 | (page 2 RAM, deleted for VT51) |
| E45 | 2102 | (page 2 RAM, deleted for VT51) |
| E46 | 2102 | (page 1 RAM, 7 bits) |
| E47 | 2102 | (page 1 RAM, 7 bits) |
| E48 | 2102 | (page 1 RAM, 7 bits) |
| E49 | 2102 | (page 1 RAM, 7 bits) |
| E50 | 2102 | (page 1 RAM, 7 bits) |
| E51 | 2102 | (page 1 RAM, 7 bits) |
| E52 | 2102 | (page 1 RAM, 7 bits) |

## KBD: Keyboard (5411170)

| Ref | Type | Notes |
|---|---|---|
| E1 | 7430 |  |
| E2 | 7430 |  |
| E3 | 74175 | (LED latch, VT61/VT62 only) |
| E4 | 74175 | (LED latch, VT61/VT62 only) |
| E5 | 74150 | (key sense mux, AC3-6 select) |
| E6 | 7442 | (row drive, AC0-2) |
| E7 | 7430 |  |
| E8 | 7430 |  |
| E9 | 7430 |  |
| E10 | 7430 |  |
| E11 | 7430 |  |
| E12 | 7430 |  |
| E13 | 7430 |  |
| E14 | 7430 |  |

## CG: 8K character generator (5411815)

| Ref | Type | Notes |
|---|---|---|
| E1 | 2608 | (DEC 23-002B4, 1Kx8 mask ROM, 7 outputs used) |
| E2 | 7404 |  |
| E3 | 7404 |  |

## EIA: VT50 EIA adapter (5411448)

| Ref | Type | Notes |
|---|---|---|
| E1 | 1489 | (MC1489 quad RS-232 receiver) |
| E2 | 1488 | (MC1488 quad RS-232 driver) |

## Reading notes and doubts

* RUT E8: the 7400 symbol on sheet 3 (pins 1-3) is labelled in a way that looks like "7402";
  sheet 2 shows E8 as a 7400, so it is listed as a 7400.
* The 8242 pinout in `dm8242.v` matches the gate pin numbers drawn on DP sheet 4
  (1,2 -> 3; 5,6 -> 4; 8,9 -> 10; 12,13 -> 11).
* PROM wiring (RUT sheet 4): address pins A-H = 5,6,7,4,3,2,1,15; ME1/CE = 13; ME2 = 14 (A8 on a
  512 x 4 part); outputs Y4..Y1 = 9..12. MAME's ROM names match: 23-124A9 at E29 and 23-125A9 at E26
  (PC 0-511), 23-126A9 at E37 and 23-127A9 at E21 (PC 512-1023).
* The character generator uses only outputs D0-D6 of the 2608, through two 7404s (E2, E3).
* UART pin functions on RUT sheet 3 match the AY-5-1013 numbering (e.g. 18 = reset DAV, 19 = DAV,
  20 = serial in, 23 = data strobe, 25 = serial out, 40 = transmit clock).

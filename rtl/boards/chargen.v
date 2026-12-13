// chargen.v -- VT52 8K CHARACTER GENERATOR board 5411815 (one sheet).
//
// Structural netlist traced from drawing MP00035 page 42 (D-CS-5411815-0-1
// rev D). ICs are instances named by E-number; the two 11-pin headers J1 and
// J2 are the ports. The board plugs onto the DP board: J1 takes the character
// code and scan row, J2 returns the seven dots of that row to DP3's video
// shift register.
//
// Contents of the sheet:
//   E1      2608 1K x 8 ROM, 23-002B4 (socket EX1): A0-A2 = AC0-AC2, the scan
//           row within the character cell; A3-A9 = DO0-DO6, the character code
//           from the memory buffer. D0-D6 are the dots, 1 = lit; D7 is unused.
//   E2, E3  7404 inverters, D0-D6 -> CD0-CD6. The VT52 shifts out CD6 first
//           and CD0 last (rightmost), after a blank column (DP3 R20).
//
// J1: 1 AC1, 2 AC0, 3 AC2, 4 DO6, 5 DO4, 6 DO5, 7 DO3, 8 DO1, 9 DO2, 10 DO0, 11 +5 V
// J2: 1-7 CD0-CD6, 8 +15 V, 9 -5 V, 10 -12 V, 11 ground
// 2608 pins: A0 24, A1 23, A2 22, A3 21, A4 20, A5 19, A6 18, A7 17, A8 16,
// A9 15; D0-D7 2-9; CS0 10, CS1 11, CS2 13, CS3 14; GND 1, VCC 12.
//
// Reads that rest on the function rather than a clean scan line:
//   - The 2608's chip selects are mask-programmed; CS2 and CS3 are drawn to
//     +5 V and CS0/CS1 to ground, and the part is taken as always selected.
//   - Jumpers W1-W8 appear on the board layout only (no connections drawn).
//
// The ROM image roms/23-002b4.hex holds the chip's contents (1 = lit); see
// tools/make_roms.py.

`timescale 1ns/1ps

module chargen #(
  parameter ROM_E1 = "../roms/23-002b4.hex",
  parameter TACC   = 450                // 2608 access time, ns
) (
  // J1
  input  wire [2:0] AC,                 // J1-2, 1, 3: AC0..AC2 (scan row)
  input  wire [6:0] DO,                 // J1-10, 8, 9, 7, 5, 6, 4: DO0..DO6 (character)
  // J2
  output wire [6:0] CD                  // J2-1..7: CD0..CD6 (dots, low = lit)
);

  wire [7:0] d;                         // E1 D0..D7
  wire nc_e2_6, nc_e2_12, nc_e3_2, nc_e3_8, nc_e3_10;

  prom #(.ADDR_W(10), .DATA_W(8), .INIT(ROM_E1), .TACC(TACC)) E1 (
    .A({DO, AC}), .CE_N(1'b0), .D(d)
  );

  // E2 7404: 1->2 D0, 3->4 D1, 11->10 D2, 9->8 D3 (5, 13 spare)
  sn7404 E2 (
    .A1(d[0]), .A2(d[1]), .A3(1'b0), .A4(d[3]), .A5(d[2]), .A6(1'b0),
    .Y1(CD[0]), .Y2(CD[1]), .Y3(nc_e2_6), .Y4(CD[3]), .Y5(CD[2]), .Y6(nc_e2_12)
  );
  // E3 7404: 13->12 D4, 3->4 D5, 5->6 D6 (1, 9, 11 spare)
  sn7404 E3 (
    .A1(1'b0), .A2(d[5]), .A3(d[6]), .A4(1'b0), .A5(1'b0), .A6(d[4]),
    .Y1(nc_e3_2), .Y2(CD[5]), .Y3(CD[6]), .Y4(nc_e3_8), .Y5(nc_e3_10), .Y6(CD[4])
  );

endmodule

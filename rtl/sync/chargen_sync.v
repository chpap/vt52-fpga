// chargen_sync.v -- VT52 8K CHARACTER GENERATOR board 5411815, synchronous
// twin of rtl/boards/chargen.v: the same E1 2608 ROM and E2/E3 7404s, with the
// ROM as prom_sync on the common clock CLK. REG_READ = 1 puts the ROM in block
// RAM with one CLK of read latency (the 2608 itself takes 450 ns).
`timescale 1ns/1ps

module chargen_sync #(
  parameter ROM_E1   = "../roms/23-002b4.hex",
  parameter REG_READ = 0
) (
  input  wire       CLK,
  input  wire [2:0] AC,                 // J1: AC0..AC2 (scan row)
  input  wire [6:0] DO,                 // J1: DO0..DO6 (character)
  output wire [6:0] CD                  // J2: CD0..CD6 (dots, low = lit)
);

  wire [7:0] d;                         // E1 D0..D7
  wire nc_e2_6, nc_e2_12, nc_e3_2, nc_e3_8, nc_e3_10;

  prom_sync #(.ADDR_W(10), .DATA_W(8), .INIT(ROM_E1), .REG_READ(REG_READ)) E1 (
    .CLK(CLK), .A({DO, AC}), .CE_N(1'b0), .D(d)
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

`timescale 1ns/1ps
// Memories: the four 512x4 microcode PROMs wired as on RUT sheet 4 (E29/E26 = PC 0-511,
// E37/E21 = PC 512-1023), checked byte-for-byte against the combined 1 KB image; the
// 2608 character ROM; and a 1K x 7 bank of 2102s as on DP sheet 2.
module tb_memory;
`include "check.vh"
  reg [9:0] pc = 0;
  wire [7:0] rom;
  // ME1 (CE) of each pair is driven from PC9 so only one pair drives the bus.
  prom #(.ADDR_W(9), .DATA_W(4), .INIT("../roms/23-124a9.hex")) e29 (.A(pc[8:0]), .CE_N( pc[9]), .D(rom[3:0]));
  prom #(.ADDR_W(9), .DATA_W(4), .INIT("../roms/23-125a9.hex")) e26 (.A(pc[8:0]), .CE_N( pc[9]), .D(rom[7:4]));
  prom #(.ADDR_W(9), .DATA_W(4), .INIT("../roms/23-126a9.hex")) e37 (.A(pc[8:0]), .CE_N(~pc[9]), .D(rom[3:0]));
  prom #(.ADDR_W(9), .DATA_W(4), .INIT("../roms/23-127a9.hex")) e21 (.A(pc[8:0]), .CE_N(~pc[9]), .D(rom[7:4]));
  reg [7:0] ref [0:1023];

  reg [9:0] ca = 0; reg cg_ce_n = 1; wire [7:0] cd;
  prom #(.ADDR_W(10), .DATA_W(8), .INIT("../roms/23-002b4.hex")) cg (.A(ca), .CE_N(cg_ce_n), .D(cd));
  reg [7:0] cgref [0:1023];

  reg [9:0] ra = 0; reg ce_n = 1, rw_n = 1; reg [6:0] din = 0; wire [6:0] dout;
  genvar b;
  generate for (b = 0; b < 7; b = b + 1) begin : ram
    i2102 #(.TACC(450)) u (.A(ra), .CE_N(ce_n), .RW_N(rw_n), .DIN(din[b]), .DOUT(dout[b]));
  end endgenerate

  integer i;
  initial begin
    $readmemh("../build/ucode_ref.hex", ref);
    $readmemh("../roms/23-002b4.hex", cgref);
    for (i = 0; i < 1024; i = i + 1) begin
      pc = i; #100;
      `CHECK(rom === ref[i], "microcode PROM bank")
    end
    #100 `CHECK(cd === 8'bz, "2608 output floats when deselected")
    cg_ce_n = 0;
    for (i = 0; i < 1024; i = i + 1) begin ca = i; #100; `CHECK(cd === cgref[i], "2608 char ROM") end
    // 2102: write a pattern, read it back, check the access time and tri-state
    ce_n = 0;
    for (i = 0; i < 1024; i = i + 1) begin
      ra = i; din = (i * 37) ^ (i >> 3); rw_n = 0; #100; rw_n = 1; #20;
    end
    for (i = 0; i < 1024; i = i + 1) begin
      ra = i; #500;
      `CHECK(dout === (((i * 37) ^ (i >> 3)) & 7'h7F), "2102 read back")
    end
    ce_n = 1; #500; `CHECK(dout === 7'bz, "2102 output tri-state when CE high")
    `DONE("tb_memory")
  end
endmodule

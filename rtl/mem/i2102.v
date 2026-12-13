`timescale 1ns/1ps
// 2102: 1024 x 1 static RAM (Intel 2102 / 2102A / 91L02). Fully static, no clock.
// CE low selects the chip. R/W low writes DIN into the addressed cell (level sensitive,
// as long as CE and R/W are both low). DOUT is tri-state, driven only while CE is low
// and R/W is high, with access time TACC.
// Pinout: A6 1, A5 2, R/W 3, A1 4, A2 5, A3 6, A4 7, A0 8, VCC 9, GND 10,
//         DIN 11, DOUT 12, CE 13, A9 14, A8 15, A7 16.
module i2102 #(parameter TACC = 500, parameter INIT = "", parameter TGLITCH = 1) (
  input  wire [9:0] A,
  input  wire CE_N, RW_N, DIN,
  output wire DOUT
);
  reg mem [0:1023];
  integer i;
  initial begin
    for (i = 0; i < 1024; i = i + 1) mem[i] = 1'b0;
    if (INIT != "") $readmemb(INIT, mem);
  end
  // Write enable goes through an inertial filter so zero-width hazards do not write.
  wire #TGLITCH wr = (CE_N === 1'b0) && (RW_N === 1'b0);
  // Level-sensitive write: the cell follows DIN while the write is active.
  always @(wr or A or DIN) if (wr) mem[A] = DIN;
  wire rd = (CE_N === 1'b0) && (RW_N === 1'b1);
  assign #TACC DOUT = rd ? mem[A] : 1'bz;
endmodule

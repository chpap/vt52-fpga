`timescale 1ns/1ps
// 74151: 1-of-8 data selector, true (Y) and inverted (W) outputs. Strobe G high: Y=0, W=1.
// Pinout: D3 1, D2 2, D1 3, D0 4, Y 5, W 6, G 7, GND 8, C 9, B 10, A 11,
//         D7 12, D6 13, D5 14, D4 15, VCC 16
module sn74151 #(parameter TPD = 20) (
  input  wire [7:0] D,
  input  wire A, B, C,
  input  wire G_N,
  output wire Y, W
);
  wire y = ~G_N & D[{C, B, A}];
  assign #TPD Y = y;
  assign #TPD W = ~y;
endmodule

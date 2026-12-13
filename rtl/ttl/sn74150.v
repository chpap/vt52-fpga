`timescale 1ns/1ps
// 74150: 1-of-16 data selector, inverted output W. Strobe G high forces W high.
// Pinout (DIP-24): E7 1, E6 2, E5 3, E4 4, E3 5, E2 6, E1 7, E0 8, G 9, W 10, D 11,
//   GND 12, C 13, B 14, A 15, E15 16, E14 17, E13 18, E12 19, E11 20, E10 21, E9 22, E8 23, VCC 24
module sn74150 #(parameter TPD = 20) (
  input  wire [15:0] E,
  input  wire A, B, C, D,
  input  wire G_N,
  output wire W
);
  assign #TPD W = G_N ? 1'b1 : ~E[{D, C, B, A}];
endmodule

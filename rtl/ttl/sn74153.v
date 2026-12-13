`timescale 1ns/1ps
// 74153: Dual 4-line to 1-line data selector. Common selects A (LSB) and B.
// Each section has its own strobe G (active low); strobe high forces that Y low.
// Pinout: 1G 1, B 2, 1C3 3, 1C2 4, 1C1 5, 1C0 6, 1Y 7, GND 8,
//         2Y 9, 2C0 10, 2C1 11, 2C2 12, 2C3 13, A 14, 2G 15, VCC 16
module sn74153 #(parameter TPD = 20) (
  input  wire [3:0] C1, C2,
  input  wire A, B,
  input  wire G1_N, G2_N,
  output wire Y1, Y2
);
  assign #TPD Y1 = ~G1_N & C1[{B, A}];
  assign #TPD Y2 = ~G2_N & C2[{B, A}];
endmodule

`timescale 1ns/1ps
// 74157: Quad 2-line to 1-line data selector, true outputs. S low selects A.
// Strobe G high forces all Y low.
// Pinout: S 1, 1A 2, 1B 3, 1Y 4, 2A 5, 2B 6, 2Y 7, GND 8,
//         3Y 9, 3B 10, 3A 11, 4Y 12, 4B 13, 4A 14, G 15, VCC 16
module sn74157 #(parameter TPD = 14) (
  input  wire [4:1] A, B,
  input  wire S, G_N,
  output wire [4:1] Y
);
  assign #TPD Y = G_N ? 4'b0000 : (S ? B : A);
endmodule

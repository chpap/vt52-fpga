`timescale 1ns/1ps
// 7485: 4-bit magnitude comparator with cascade inputs.
// Pinout: B3 1, IALTB 2, IAEQB 3, IAGTB 4, AGTB 5, AEQB 6, ALTB 7, GND 8,
//         B0 9, A0 10, B1 11, A1 12, A2 13, B2 14, A3 15, VCC 16
// When the words are equal the cascade inputs decide, including the odd
// combinations from the TI function table (IAEQB high forces A=B only;
// IAGTB=IALTB=1 gives all low; all three low gives AGTB=ALTB=1).
module sn7485 #(parameter TPD = 23) (
  input  wire [3:0] A, B,
  input  wire IAGTB, IAEQB, IALTB,
  output wire AGTB, AEQB, ALTB
);
  wire gt = A > B, lt = A < B, eq = A == B;
  assign #TPD AGTB = gt | (eq & ~IAEQB & ~IALTB);
  assign #TPD ALTB = lt | (eq & ~IAEQB & ~IAGTB);
  assign #TPD AEQB = eq & IAEQB;
endmodule

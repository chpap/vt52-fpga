`timescale 1ns/1ps
// 7437: Quad 2-input NAND buffer
// Pinout (DIP-14): same pinout as 7400
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7437 #(parameter TPD = 13) (
  input  wire A1, B1, A2, B2, A3, B3, A4, B4,
  output wire Y1, Y2, Y3, Y4
);
  assign #TPD Y1 = ~(A1 & B1);
  assign #TPD Y2 = ~(A2 & B2);
  assign #TPD Y3 = ~(A3 & B3);
  assign #TPD Y4 = ~(A4 & B4);
endmodule

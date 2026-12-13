`timescale 1ns/1ps
// 74H10: Triple 3-input NAND, high speed (74H)
// Pinout (DIP-14): pinout as 7410
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn74h10 #(parameter TPD = 6) (
  input  wire A1, B1, C1, A2, B2, C2, A3, B3, C3,
  output wire Y1, Y2, Y3
);
  assign #TPD Y1 = ~(A1 & B1 & C1);
  assign #TPD Y2 = ~(A2 & B2 & C2);
  assign #TPD Y3 = ~(A3 & B3 & C3);
endmodule

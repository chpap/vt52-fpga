`timescale 1ns/1ps
// 7440: Dual 4-input NAND buffer
// Pinout (DIP-14): same pinout as 7420
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7440 #(parameter TPD = 13) (
  input  wire A1, B1, C1, D1, A2, B2, C2, D2,
  output wire Y1, Y2
);
  assign #TPD Y1 = ~(A1 & B1 & C1 & D1);
  assign #TPD Y2 = ~(A2 & B2 & C2 & D2);
endmodule

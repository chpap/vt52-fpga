`timescale 1ns/1ps
// 7400: Quad 2-input NAND
// Pinout (DIP-14): 1A1 1B2 1Y3 2A4 2B5 2Y6 GND7 3Y8 3A9 3B10 4Y11 4A12 4B13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7400 #(parameter TPD = 10) (
  input  wire A1, B1, A2, B2, A3, B3, A4, B4,
  output wire Y1, Y2, Y3, Y4
);
  assign #TPD Y1 = ~(A1 & B1);
  assign #TPD Y2 = ~(A2 & B2);
  assign #TPD Y3 = ~(A3 & B3);
  assign #TPD Y4 = ~(A4 & B4);
endmodule

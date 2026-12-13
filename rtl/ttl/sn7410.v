`timescale 1ns/1ps
// 7410: Triple 3-input NAND
// Pinout (DIP-14): 1A1 1B2 2A3 2B4 2C5 2Y6 GND7 3Y8 3A9 3B10 3C11 1Y12 1C13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7410 #(parameter TPD = 10) (
  input  wire A1, B1, C1, A2, B2, C2, A3, B3, C3,
  output wire Y1, Y2, Y3
);
  assign #TPD Y1 = ~(A1 & B1 & C1);
  assign #TPD Y2 = ~(A2 & B2 & C2);
  assign #TPD Y3 = ~(A3 & B3 & C3);
endmodule

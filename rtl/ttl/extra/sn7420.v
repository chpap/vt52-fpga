`timescale 1ns/1ps
// 7420: Dual 4-input NAND
// Pinout (DIP-14): 1A1 1B2 NC3 1C4 1D5 1Y6 GND7 2Y8 2A9 2B10 NC11 2C12 2D13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7420 #(parameter TPD = 10) (
  input  wire A1, B1, C1, D1, A2, B2, C2, D2,
  output wire Y1, Y2
);
  assign #TPD Y1 = ~(A1 & B1 & C1 & D1);
  assign #TPD Y2 = ~(A2 & B2 & C2 & D2);
endmodule

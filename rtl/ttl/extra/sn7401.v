`timescale 1ns/1ps
// 7401: Quad 2-input NAND, open collector (open collector: drives 0 or z, needs a pullup)
// Pinout (DIP-14): 1Y1 1A2 1B3 2Y4 2A5 2B6 GND7 3A8 3B9 3Y10 4A11 4B12 4Y13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7401 #(parameter TPD = 35) (
  input  wire A1, B1, A2, B2, A3, B3, A4, B4,
  output tri  Y1, Y2, Y3, Y4
);
  assign #TPD Y1 = (~(A1 & B1)) ? 1'bz : 1'b0;
  assign #TPD Y2 = (~(A2 & B2)) ? 1'bz : 1'b0;
  assign #TPD Y3 = (~(A3 & B3)) ? 1'bz : 1'b0;
  assign #TPD Y4 = (~(A4 & B4)) ? 1'bz : 1'b0;
endmodule

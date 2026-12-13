`timescale 1ns/1ps
// 7405: Hex inverter, open collector (open collector: drives 0 or z, needs a pullup)
// Pinout (DIP-14): pinout as 7404
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7405 #(parameter TPD = 35) (
  input  wire A1, A2, A3, A4, A5, A6,
  output tri  Y1, Y2, Y3, Y4, Y5, Y6
);
  assign #TPD Y1 = (~(A1)) ? 1'bz : 1'b0;
  assign #TPD Y2 = (~(A2)) ? 1'bz : 1'b0;
  assign #TPD Y3 = (~(A3)) ? 1'bz : 1'b0;
  assign #TPD Y4 = (~(A4)) ? 1'bz : 1'b0;
  assign #TPD Y5 = (~(A5)) ? 1'bz : 1'b0;
  assign #TPD Y6 = (~(A6)) ? 1'bz : 1'b0;
endmodule

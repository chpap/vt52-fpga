`timescale 1ns/1ps
// 7404: Hex inverter
// Pinout (DIP-14): 1A1 1Y2 2A3 2Y4 3A5 3Y6 GND7 4Y8 4A9 5Y10 5A11 6Y12 6A13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7404 #(parameter TPD = 10) (
  input  wire A1, A2, A3, A4, A5, A6,
  output wire Y1, Y2, Y3, Y4, Y5, Y6
);
  assign #TPD Y1 = ~(A1);
  assign #TPD Y2 = ~(A2);
  assign #TPD Y3 = ~(A3);
  assign #TPD Y4 = ~(A4);
  assign #TPD Y5 = ~(A5);
  assign #TPD Y6 = ~(A6);
endmodule

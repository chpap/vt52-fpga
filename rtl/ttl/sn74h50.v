`timescale 1ns/1ps
// 74H50: Dual 2-wide 2-input AND-OR-INVERT gate (one section expandable), high speed.
// Y1 = ~((A1&B1) | (C1&D1) | X), where X is the expander input (tie 0 if unused).
// Y2 = ~((A2&B2) | (C2&D2)).
// Pinout: 1A 1, 2A 2, 2B 3, 2C 4, 2D 5, 2Y 6, GND 7, 1Y 8, 1C 9, 1D 10, 1X_ 11, 1X 12, 1B 13, VCC 14
// (The VT52 uses pins 1/13 and 9/10 for section 1 and 2/3, 4/5 for section 2.)
module sn74h50 #(parameter TPD = 8) (
  input  wire A1, B1, C1, D1, X1,
  input  wire A2, B2, C2, D2,
  output wire Y1, Y2
);
  assign #TPD Y1 = ~((A1 & B1) | (C1 & D1) | X1);
  assign #TPD Y2 = ~((A2 & B2) | (C2 & D2));
endmodule

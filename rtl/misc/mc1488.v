`timescale 1ns/1ps
// MC1488 quad RS-232 line driver, modelled at logic level: the output is the logic
// NAND of the inputs (gate 1 is a single-input inverter). A logic 1 here stands for the
// positive (space) line voltage and 0 for the negative (mark) voltage.
// Pinout: VEE 1, 1A 2, 1Y 3, 2A 4, 2B 5, 2Y 6, GND 7, 3Y 8, 3A 9, 3B 10, 4Y 11, 4A 12, 4B 13, VCC 14
module mc1488 #(parameter TPD = 300) (
  input  wire A1, A2, B2, A3, B3, A4, B4,
  output wire Y1, Y2, Y3, Y4
);
  assign #TPD Y1 = ~A1;
  assign #TPD Y2 = ~(A2 & B2);
  assign #TPD Y3 = ~(A3 & B3);
  assign #TPD Y4 = ~(A4 & B4);
endmodule

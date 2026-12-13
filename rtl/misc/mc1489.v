`timescale 1ns/1ps
// MC1489 quad RS-232 line receiver, at logic level: Y = ~A (an RS-232 space, positive
// voltage, modelled as 1 gives 0 out). The response-control pins (C) only set the
// threshold/filtering and are ignored. An open input reads as mark (output 1).
// Pinout: 1A 1, 1C 2, 1Y 3, 2A 4, 2C 5, 2Y 6, GND 7, 3Y 8, 3C 9, 3A 10, 4Y 11, 4C 12, 4A 13, VCC 14
module mc1489 #(parameter TPD = 50) (
  input  wire A1, A2, A3, A4,
  output wire Y1, Y2, Y3, Y4
);
  assign #TPD Y1 = (A1 === 1'b1) ? 1'b0 : 1'b1;
  assign #TPD Y2 = (A2 === 1'b1) ? 1'b0 : 1'b1;
  assign #TPD Y3 = (A3 === 1'b1) ? 1'b0 : 1'b1;
  assign #TPD Y4 = (A4 === 1'b1) ? 1'b0 : 1'b1;
endmodule

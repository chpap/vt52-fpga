`timescale 1ns/1ps
// 74121: Monostable multivibrator (non-retriggerable) with Schmitt trigger input.
// Triggers when B rises while (A1 & A2) is low, or when (A1 & A2) falls while B is high.
// Pulse width = 0.7 * Rext * Cext; here it is the PULSE_NS parameter.
// Pinout: Q_ 1, NC 2, A1 3, A2 4, B 5, Q 6, GND 7, NC 8, Rint 9, Cext 10, Rext/Cext 11, NC 12, NC 13, VCC 14
module sn74121 #(parameter TPD = 40, parameter real PULSE_NS = 1000.0) (
  input  wire A1_N, A2_N, B,
  output reg  Q = 1'b0,
  output wire Q_N
);
  wire a = A1_N & A2_N;   // trigger when this falls (with B high)
  wire t = ~a & B;        // rising edge of t triggers
  always @(posedge t)
    if (!Q) begin
      Q <= #TPD 1'b1;
      Q <= #(TPD + PULSE_NS) 1'b0;
    end
  assign Q_N = ~Q;
endmodule

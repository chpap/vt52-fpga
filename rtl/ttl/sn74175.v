`timescale 1ns/1ps
// 74175: Quad D flip-flop with true and complement outputs, common clock and clear.
// Rising-edge clock; CLR low clears asynchronously.
// Pinout: CLR 1, 1Q 2, 1Q_ 3, 1D 4, 2D 5, 2Q_ 6, 2Q 7, GND 8, CLK 9,
//         3Q 10, 3Q_ 11, 3D 12, 4D 13, 4Q_ 14, 4Q 15, VCC 16
module sn74175 #(parameter TPD = 21, parameter TGLITCH = 1) (
  input  wire [4:1] D,
  input  wire CLK, CLR_N,
  output wire [4:1] Q, Q_N
);
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH clr_n = CLR_N;
  reg [4:1] q = 4'd0;
  always @(posedge CLK) if (clr_n !== 1'b0) q <= D;
  always @(clr_n) if (!clr_n) q <= 4'd0;
  assign #TPD Q   = q;
  assign #TPD Q_N = ~q;
endmodule

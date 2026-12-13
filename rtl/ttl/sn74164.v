`timescale 1ns/1ps
// 74164: 8-bit serial-in, parallel-out shift register. Serial data = A & B.
// Shifts on the rising CLK edge (QA <= A&B, QB <= QA, ...). CLR low clears asynchronously.
// Pinout: A 1, B 2, QA 3, QB 4, QC 5, QD 6, GND 7, CLK 8, CLR 9,
//         QE 10, QF 11, QG 12, QH 13, VCC 14
module sn74164 #(parameter TPD = 25, parameter TGLITCH = 1) (
  input  wire A, B, CLK, CLR_N,
  output wire QA, QB, QC, QD, QE, QF, QG, QH
);
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH clr_n = CLR_N;
  reg [7:0] q = 8'd0;   // q[0] = QA
  always @(posedge CLK) if (clr_n !== 1'b0) q <= {q[6:0], A & B};
  always @(clr_n) if (!clr_n) q <= 8'd0;
  assign #TPD {QH, QG, QF, QE, QD, QC, QB, QA} = q;
endmodule

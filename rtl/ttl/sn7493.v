`timescale 1ns/1ps
// 7493: 4-bit binary ripple counter = divide-by-2 (CKA -> QA) plus divide-by-8 (CKB -> QB..QD).
// Modelled as a real ripple chain: each stage toggles on the falling edge of the
// previous stage's output, with TPD per stage, so the intermediate states appear.
// R0(1)&R0(2) high clears asynchronously.
// Pinout: CKB 1, R0(1) 2, R0(2) 3, NC 4, VCC 5, NC 6, NC 7, QC 8,
//         QB 9, GND 10, QD 11, QA 12, NC 13, CKA 14
module sn7493 #(parameter TPD = 16, parameter TGLITCH = 1) (
  input  wire CKA_N, CKB_N,
  input  wire R01, R02,
  output reg  QA = 1'b0, QB = 1'b0, QC = 1'b0, QD = 1'b0
);
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH r0 = R01 & R02;
  always @(negedge CKA_N) if (!r0) QA <= #TPD ~QA;
  always @(negedge CKB_N) if (!r0) QB <= #TPD ~QB;
  always @(negedge QB)    if (!r0) QC <= #TPD ~QC;
  always @(negedge QC)    if (!r0) QD <= #TPD ~QD;
  always @(posedge r0) begin QA <= #TPD 1'b0; QB <= #TPD 1'b0; QC <= #TPD 1'b0; QD <= #TPD 1'b0; end
endmodule

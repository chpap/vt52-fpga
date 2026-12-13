`timescale 1ns/1ps
// 7490: Decade counter = divide-by-2 (CKA -> QA) plus divide-by-5 (CKB -> QB..QD).
// Both sections count on the falling clock edge. For BCD, tie QA to CKB.
// R0(1)&R0(2) high clears to 0; R9(1)&R9(2) high sets 9 and has priority.
// Pinout: CKB 1, R0(1) 2, R0(2) 3, NC 4, VCC 5, R9(1) 6, R9(2) 7, QC 8,
//         QB 9, GND 10, QD 11, QA 12, NC 13, CKA 14
module sn7490 #(parameter TPD = 18, parameter TGLITCH = 1) (
  input  wire CKA_N, CKB_N,
  input  wire R01, R02, R91, R92,
  output wire QA, QB, QC, QD
);
  reg       a = 1'b0;
  reg [2:0] b = 3'd0;          // {QD,QC,QB}
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH r0 = R01 & R02, r9 = R91 & R92;
  always @(negedge CKA_N) if (!r0 && !r9) a <= ~a;
  // The /5 section counts 0,1,2,3,4,0. States 5..7 are only reachable at power-up;
  // they are assumed to fall back as 5->2, 6->7, 7->4 (not checked against silicon).
  always @(negedge CKB_N)
    if (!r0 && !r9)
      case (b)
        3'd0: b <= 3'd1; 3'd1: b <= 3'd2; 3'd2: b <= 3'd3; 3'd3: b <= 3'd4;
        3'd4: b <= 3'd0; 3'd5: b <= 3'd2; 3'd6: b <= 3'd7; 3'd7: b <= 3'd4;
      endcase
  always @(r0 or r9)
    if (r9)      begin a <= 1'b1; b <= 3'd4; end   // 1001: QA=1, QD=1
    else if (r0) begin a <= 1'b0; b <= 3'd0; end
  assign #TPD QA = a;
  assign #TPD {QD, QC, QB} = b;
endmodule

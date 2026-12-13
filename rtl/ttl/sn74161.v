`timescale 1ns/1ps
// 74161: Synchronous 4-bit binary counter, asynchronous clear, synchronous load.
// Counts on the rising CLK edge when ENP = ENT = 1. RCO = ENT & (Q == 15).
// (74163 is the same with a synchronous clear: set SYNC_CLR = 1.)
// Pinout: CLR 1, CLK 2, A 3, B 4, C 5, D 6, ENP 7, GND 8,
//         LOAD 9, ENT 10, QD 11, QC 12, QB 13, QA 14, RCO 15, VCC 16
module sn74161 #(parameter TPD = 20, parameter SYNC_CLR = 0, parameter TGLITCH = 1) (
  input  wire CLK, CLR_N, LOAD_N, ENP, ENT,
  input  wire A, B, C, D,
  output wire QA, QB, QC, QD, RCO
);
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH clr_n = CLR_N;
  reg [3:0] q = 4'd0;
  always @(posedge CLK)
    if (SYNC_CLR && !CLR_N) q <= 4'd0;
    else if (clr_n !== 1'b0 || SYNC_CLR) begin
      if (!LOAD_N)          q <= {D, C, B, A};
      else if (ENP && ENT)  q <= q + 4'd1;
    end
  generate if (!SYNC_CLR) begin : aclr
    always @(clr_n) if (!clr_n) q <= 4'd0;
  end endgenerate
  assign #TPD {QD, QC, QB, QA} = q;
  assign #TPD RCO = ENT & (q == 4'hF);
endmodule

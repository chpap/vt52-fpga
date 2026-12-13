`timescale 1ns/1ps
// 7474: Dual D flip-flop, positive-edge triggered, async preset and clear (active low).
// Pinout: 1CLR1 1D2 1CK3 1PR4 1Q5 1Q_6 GND7 2Q_8 2Q9 2PR10 2CK11 2D12 2CLR13 VCC14
// PRE and CLR both low gives Q = Q_N = 1 (as the real part does).
module sn7474 #(parameter TPD = 20) (
  input  wire D1, CLK1, PRE1_N, CLR1_N,
  input  wire D2, CLK2, PRE2_N, CLR2_N,
  output wire Q1, Q1_N, Q2, Q2_N
);
  ttl_dff_pc #(.TPD(TPD)) ff1 (.D(D1), .CLK(CLK1), .PRE_N(PRE1_N), .CLR_N(CLR1_N), .Q(Q1), .Q_N(Q1_N));
  ttl_dff_pc #(.TPD(TPD)) ff2 (.D(D2), .CLK(CLK2), .PRE_N(PRE2_N), .CLR_N(CLR2_N), .Q(Q2), .Q_N(Q2_N));
endmodule

// One D flip-flop section with async preset/clear. Used by 7474 and 74174/74175 style parts.
module ttl_dff_pc #(parameter TPD = 20, parameter TGLITCH = 1) (
  input  wire D, CLK, PRE_N, CLR_N,
  output wire Q, Q_N
);
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH pre_n = PRE_N, clr_n = CLR_N;
  reg q = 1'b0;
  always @(posedge CLK)
    if (pre_n === 1'b1 && clr_n === 1'b1) q <= D;
  // Asynchronous inputs are level sensitive and override the clock.
  always @(pre_n or clr_n)
    if (!clr_n)      q <= 1'b0;
    else if (!pre_n) q <= 1'b1;
  wire both = (pre_n === 1'b0) && (clr_n === 1'b0);
  assign #TPD Q   = both ? 1'b1 : q;
  assign #TPD Q_N = both ? 1'b1 : ~q;
endmodule

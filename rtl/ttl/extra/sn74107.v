`timescale 1ns/1ps
// 74107: Dual J-K flip-flop with clear, negative-edge triggered (master-slave in the
// original; modelled as edge-triggered on the falling clock edge).
// Pinout: 1J1 1Q_2 1Q3 1K4 2Q5 2Q_6 GND7 2J8 2CK9 2CLR10 2K11 1CK12 1CLR13 VCC14
module sn74107 #(parameter TPD = 20) (
  input  wire J1, K1, CLK1, CLR1_N,
  input  wire J2, K2, CLK2, CLR2_N,
  output wire Q1, Q1_N, Q2, Q2_N
);
  ttl_jk #(.TPD(TPD)) f1 (.J(J1), .K(K1), .CLK(CLK1), .PRE_N(1'b1), .CLR_N(CLR1_N), .Q(Q1), .Q_N(Q1_N));
  ttl_jk #(.TPD(TPD)) f2 (.J(J2), .K(K2), .CLK(CLK2), .PRE_N(1'b1), .CLR_N(CLR2_N), .Q(Q2), .Q_N(Q2_N));
endmodule

// One negative-edge J-K section with async preset/clear (7476, 74107, 74112 share it).
module ttl_jk #(parameter TPD = 20) (
  input  wire J, K, CLK, PRE_N, CLR_N,
  output wire Q, Q_N
);
  reg q = 1'b0;
  always @(negedge CLK)
    if (PRE_N === 1'b1 && CLR_N === 1'b1)
      case ({J, K})
        2'b01: q <= 1'b0;
        2'b10: q <= 1'b1;
        2'b11: q <= ~q;
        default: ;
      endcase
  always @(PRE_N or CLR_N)
    if (!CLR_N)      q <= 1'b0;
    else if (!PRE_N) q <= 1'b1;
  wire both = (PRE_N === 1'b0) && (CLR_N === 1'b0);
  assign #TPD Q   = both ? 1'b1 : q;
  assign #TPD Q_N = both ? 1'b1 : ~q;
endmodule

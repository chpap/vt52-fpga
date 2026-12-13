`timescale 1ns/1ps
// 7476: Dual J-K flip-flop with preset and clear, negative-edge (master-slave) clock.
// Pinout (DIP-16): 1CK1 1PR2 1CLR3 1J4 VCC5 2CK6 2PR7 2CLR8 2J9 2Q_10 2Q11 2K12 GND13 1Q_14 1Q15 1K16
module sn7476 #(parameter TPD = 20) (
  input  wire J1, K1, CLK1, PRE1_N, CLR1_N,
  input  wire J2, K2, CLK2, PRE2_N, CLR2_N,
  output wire Q1, Q1_N, Q2, Q2_N
);
  ttl_jk #(.TPD(TPD)) f1 (.J(J1), .K(K1), .CLK(CLK1), .PRE_N(PRE1_N), .CLR_N(CLR1_N), .Q(Q1), .Q_N(Q1_N));
  ttl_jk #(.TPD(TPD)) f2 (.J(J2), .K(K2), .CLK(CLK2), .PRE_N(PRE2_N), .CLR_N(CLR2_N), .Q(Q2), .Q_N(Q2_N));
endmodule

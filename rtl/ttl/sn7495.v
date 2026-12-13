`timescale 1ns/1ps
// 7495: 4-bit parallel-access shift register (shift right A->D, or parallel load).
// MODE low: shift on the falling edge of CLK1 (QA <= SER, QB <= QA, ...).
// MODE high: parallel load A..D on the falling edge of CLK2.
// (Shift-left is done externally by wiring QD->C, QC->B, QB->A and using mode high.)
// Pinout: SER 1, A 2, B 3, C 4, D 5, MODE 6, GND 7, CLK2 8, CLK1 9,
//         QD 10, QC 11, QB 12, QA 13, VCC 14
module sn7495 #(parameter TPD = 22) (
  input  wire SER, A, B, C, D, MODE, CLK1_N, CLK2_N,
  output wire QA, QB, QC, QD
);
  reg [3:0] q = 4'd0;   // q[0] = QA
  always @(negedge CLK1_N) if (MODE === 1'b0) q <= {q[2:0], SER};
  always @(negedge CLK2_N) if (MODE === 1'b1) q <= {D, C, B, A};
  assign #TPD {QD, QC, QB, QA} = q;
endmodule

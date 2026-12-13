`timescale 1ns/1ps
// 74155: Dual 2-line to 4-line decoder/demultiplexer, active-low outputs, common selects A, B.
// Section 1 is enabled when 1C (data, active high) = 1 and 1G = 0.
// Section 2 is enabled when 2C (active low) = 0 and 2G = 0.
// Tie 1C to 2C as a third select C and 1G to 2G as the strobe for a 3-to-8 decoder:
// C = 0 gives outputs 0-3 on 2Y0-2Y3, C = 1 gives outputs 4-7 on 1Y0-1Y3.
// Pinout: 1C 1, 1G 2, B 3, 1Y3 4, 1Y2 5, 1Y1 6, 1Y0 7, GND 8,
//         2Y0 9, 2Y1 10, 2Y2 11, 2Y3 12, A 13, 2G 14, 2C 15, VCC 16
module sn74155 #(parameter TPD = 21) (
  input  wire A, B,
  input  wire C1, G1_N,        // 1C active high
  input  wire C2_N, G2_N,      // 2C active low
  output wire [3:0] Y1_N, Y2_N
);
  wire en1 = C1 & ~G1_N;
  wire en2 = ~C2_N & ~G2_N;
  wire [1:0] s = {B, A};
  genvar i;
  generate for (i = 0; i < 4; i = i + 1) begin : g
    assign #TPD Y1_N[i] = ~(en1 & (s == i));
    assign #TPD Y2_N[i] = ~(en2 & (s == i));
  end endgenerate
endmodule

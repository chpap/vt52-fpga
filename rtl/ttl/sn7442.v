`timescale 1ns/1ps
// 7442: BCD-to-decimal decoder, active-low outputs. Inputs 10..15 give all outputs high.
// Pinout: Y0 1, Y1 2, Y2 3, Y3 4, Y4 5, Y5 6, Y6 7, GND 8, Y7 9, Y8 10, Y9 11,
//         D 12, C 13, B 14, A 15, VCC 16   (A = D0 = LSB)
module sn7442 #(parameter TPD = 17) (
  input  wire A, B, C, D,
  output wire [9:0] Y_N
);
  wire [3:0] n = {D, C, B, A};
  genvar i;
  generate for (i = 0; i < 10; i = i + 1) begin : g
    assign #TPD Y_N[i] = ~(n == i);
  end endgenerate
endmodule

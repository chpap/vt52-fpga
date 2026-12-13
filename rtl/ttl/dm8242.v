`timescale 1ns/1ps
// 8242 (DM8242 / N8242): 4-bit equality comparator, exclusive-NOR with open-collector outputs.
// Each output is released (z, pulled high externally) when its bit pair is equal and pulls
// low when they differ. The four outputs are normally wired together (wired-AND) to give
// an A = B signal, which is how the VT52 uses it.
// Pinout: A1 1, B1 2, Y1 3, Y2 4, B2 5, A2 6, GND 7, A3 8, B3 9, Y3 10, Y4 11, B4 12, A4 13, VCC 14
// (pinout from the National data sheet; verify against the schematic before wiring by pin number)
module dm8242 #(parameter TPD = 20) (
  input  wire [4:1] A, B,
  output tri  [4:1] Y
);
  genvar i;
  generate for (i = 1; i <= 4; i = i + 1) begin : g
    assign #TPD Y[i] = (A[i] ~^ B[i]) ? 1'bz : 1'b0;
  end endgenerate
endmodule

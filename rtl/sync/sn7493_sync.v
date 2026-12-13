// 7493 4-bit binary counter, synchronous twin. The /8 section is a true binary
// counter here (no ripple states).
module sn7493_sync (
  input  wire CLK,
  input  wire CKA_N, CKB_N, R01, R02,
  output wire QA, QB, QC, QD
);
  reg a = 1'b0; reg [2:0] b = 3'd0;
  wire fa, fb, x1, x2;
  sync_edge ea (.CLK(CLK), .PIN(CKA_N), .RISE(x1), .FALL(fa));
  sync_edge eb (.CLK(CLK), .PIN(CKB_N), .RISE(x2), .FALL(fb));
  wire r0 = R01 & R02;
  always @(posedge CLK)
    if (r0) begin a <= 1'b0; b <= 3'd0; end
    else begin if (fa) a <= ~a; if (fb) b <= b + 3'd1; end
  assign QA = r0 ? 1'b0 : a;
  assign {QD, QC, QB} = r0 ? 3'd0 : b;
endmodule

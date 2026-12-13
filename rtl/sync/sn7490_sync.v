// 7490 decade counter, synchronous twin. QA->CKB cascading works because the QA
// change is seen as a CKB edge one system clock later.
module sn7490_sync (
  input  wire CLK,
  input  wire CKA_N, CKB_N, R01, R02, R91, R92,
  output wire QA, QB, QC, QD
);
  reg a = 1'b0; reg [2:0] b = 3'd0;
  wire fa, fb, ra_, rb_;
  sync_edge ea (.CLK(CLK), .PIN(CKA_N), .RISE(ra_), .FALL(fa));
  sync_edge eb (.CLK(CLK), .PIN(CKB_N), .RISE(rb_), .FALL(fb));
  wire r0 = R01 & R02, r9 = R91 & R92;
  always @(posedge CLK)
    if (r9)      begin a <= 1'b1; b <= 3'd4; end
    else if (r0) begin a <= 1'b0; b <= 3'd0; end
    else begin
      if (fa) a <= ~a;
      if (fb) case (b)
        3'd0: b <= 3'd1; 3'd1: b <= 3'd2; 3'd2: b <= 3'd3; 3'd3: b <= 3'd4;
        3'd4: b <= 3'd0; 3'd5: b <= 3'd2; 3'd6: b <= 3'd7; 3'd7: b <= 3'd4;
      endcase
    end
  assign QA = r9 ? 1'b1 : r0 ? 1'b0 : a;
  assign {QD, QC, QB} = r9 ? 3'd4 : r0 ? 3'd0 : b;
endmodule

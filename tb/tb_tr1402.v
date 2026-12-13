`timescale 1ns/1ps
// tb_tr1402 -- the TR1402 model (rtl/uart/tr1402.v, ported from TR1602.vhd)
// and its synchronous twin (tr1402_sync.v). A (async) and T (sync) transmit
// the same characters from the same pins; their TRO lines must match to within
// two CLK. B (async) and R (sync) both receive A's line on a clock 1% fast.
// Covers 8N2 (VT52 default), 7E1, 8O1, DR reset by DRR, overrun, framing error.
module tb_tr1402;
  `include "check.vh"
  reg CLK = 0;
  always #(500.0 / 27.648) CLK = ~CLK;
  reg mr = 1, pi = 1, sbs = 1, wls1 = 1, wls2 = 1, epe = 0;
  reg tclk = 0, rclk = 0;
  always #(1000.0/2/0.1536) tclk = ~tclk;          // 153.6 kHz = 9600 baud x 16
  always #(1000.0/2/0.1536/1.01) rclk = ~rclk;     // receivers 1% fast
  reg [8:1] tr = 0; reg thrl = 1, drr = 1, force_space = 0;
  wire tro_a, thre_a, tre_a, tro_t, thre_t, tre_t;
  wire dr_b, pe_b, fe_b, oe_b, dr_r, pe_r, fe_r, oe_r;
  wire [8:1] rr_b, rr_r;
  wire line = tro_a & ~force_space;
  tr1402 A (.MR(mr), .CRL(1'b1), .PI(pi), .SBS(sbs), .WLS1(wls1), .WLS2(wls2), .EPE(epe),
    .TRC(tclk), .TR(tr), .THRL(thrl), .TRO(tro_a), .THRE(thre_a), .TRE(tre_a),
    .RRC(1'b0), .RI(1'b1), .DRR(1'b1), .RRD(1'b1), .SFD(1'b0), .RR(), .DR(), .PE(), .FE(), .OE());
  tr1402_sync T (.CLK(CLK), .MR(mr), .CRL(1'b1), .PI(pi), .SBS(sbs), .WLS1(wls1), .WLS2(wls2), .EPE(epe),
    .TRC(tclk), .TR(tr), .THRL(thrl), .TRO(tro_t), .THRE(thre_t), .TRE(tre_t),
    .RRC(1'b0), .RI(1'b1), .DRR(1'b1), .RRD(1'b1), .SFD(1'b0), .RR(), .DR(), .PE(), .FE(), .OE());
  tr1402 B (.MR(mr), .CRL(1'b1), .PI(pi), .SBS(sbs), .WLS1(wls1), .WLS2(wls2), .EPE(epe),
    .TRC(1'b0), .TR(8'h00), .THRL(1'b1), .TRO(), .THRE(), .TRE(),
    .RRC(rclk), .RI(line), .DRR(drr), .RRD(1'b0), .SFD(1'b0), .RR(rr_b), .DR(dr_b), .PE(pe_b), .FE(fe_b), .OE(oe_b));
  tr1402_sync R (.CLK(CLK), .MR(mr), .CRL(1'b1), .PI(pi), .SBS(sbs), .WLS1(wls1), .WLS2(wls2), .EPE(epe),
    .TRC(1'b0), .TR(8'h00), .THRL(1'b1), .TRO(), .THRE(), .TRE(),
    .RRC(rclk), .RI(line), .DRR(drr), .RRD(1'b0), .SFD(1'b0), .RR(rr_r), .DR(dr_r), .PE(pe_r), .FE(fe_r), .OE(oe_r));

  // async vs sync transmitter: every TRO edge of A must be matched by T
  realtime ta = 0, tt = 0; integer nedge = 0, nlate = 0;
  always @(tro_a) if (!mr) begin ta = $realtime; nedge = nedge + 1; end
  always @(tro_t) if (!mr) begin tt = $realtime; if (tt - ta > 2 * 36.2 + 60 || tt < ta) begin nlate = nlate + 1; if (nlate < 6) $display("    TRO edge at %0t, sync at %0t, a %b t %b", ta, tt, tro_a, tro_t); end end

  task send(input [8:1] c); begin
    wait (thre_a === 1'b1); #200; tr = c; thrl = 0; #500; thrl = 1; #1000;
  end endtask
  task expect(input [8:1] c, input pe, input fe, input oe, input [8*28:1] what); begin
    wait (dr_b === 1'b1 && dr_r === 1'b1); #1000;
    if (rr_b !== c || rr_r !== c || oe_b || fe_b || pe_b) $display("    got %h/%h pe %b fe %b oe %b, expected %h", rr_b, rr_r, pe_b, fe_b, oe_b, c);
    `CHECK(rr_b === c && pe_b === pe && fe_b === fe && oe_b === oe, what)
    `CHECK(rr_r === c && pe_r === pe && fe_r === fe && oe_r === oe, {what, " (sync)"})
    drr = 0; #500; drr = 1; #500;
    `CHECK(dr_b === 1'b0 && dr_r === 1'b0, "DR reset by DRR")
  end endtask
  integer i;
  initial begin
    #2000 mr = 0; #2000;
    `CHECK(tro_a === 1'b1 && thre_a === 1'b1 && tre_a === 1'b1 && tro_t === 1'b1 && thre_t === 1'b1 && tre_t === 1'b1,
           "idle line marks after reset")
    for (i = 0; i < 6; i = i + 1) begin                       // 8N2
      send(8'h41 + i * 37); expect(8'h41 + i * 37, 0, 0, 0, "8N2 character");
    end
    send(8'h31); send(8'h32);                                 // back to back: THR double buffer
    expect(8'h31, 0, 0, 0, "8N2 first of two");
    expect(8'h32, 0, 0, 0, "8N2 second of two");
    wls1 = 0; pi = 0; epe = 1; sbs = 0; #1000;                // 7E1
    send(8'h53); expect(8'h53, 0, 0, 0, "7E1 character");
    send(8'h87); expect(8'h07, 0, 0, 0, "7E1 drops bit 8");
    wls1 = 1; epe = 0; #1000;                                 // 8O1
    send(8'hA5); expect(8'hA5, 0, 0, 0, "8O1 character");
    pi = 1; sbs = 1; #1000;                                   // overrun: two in, no DRR
    send(8'h11); send(8'h22);
    #(2 * 12 * 104167 + 200000);
    `CHECK(rr_b === 8'h22 && oe_b === 1'b1 && rr_r === 8'h22 && oe_r === 1'b1, "overrun flagged")
    drr = 0; #500; drr = 1;
    send(8'hFF);                                              // framing: space during the stop bit
    @(posedge A.tx_busy); #(9.8 * 104167); force_space = 1; #(1.7 * 104167); force_space = 0;
    #300000;
    `CHECK(fe_b === 1'b1 && fe_r === 1'b1, "framing error flagged")
    $display("  %0d TRO edges, %0d where the sync twin was late or early", nedge, nlate);
    `CHECK(nedge > 60 && nlate == 0, "sync transmitter follows async")
    `DONE("tb_tr1402")
  end
endmodule

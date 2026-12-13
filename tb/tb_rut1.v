// tb_rut1 -- checks the RUT1 timing sheet against the VT52 timing it must produce.
`timescale 1ns/1ps
module tb_rut1;
  `include "check.vh"

  wire B_OSC_A, TE, TF, TW, TG, TH, TJ, T2H, EN_CYCLE_L;
  wire HORIZ_L, SYNC_L, H_FLY_H, VERT_H, TSC_L, AUTO_INC_X_H, VSR_LD_H, CURSOR_LD_H, CFF_L, HZ60_J;
  wire B9600, B4800, B2400, B1200, B600, B300, B150, B110, B75;
  wire INIT_H, INIT_L, BINIT_L;
  reg  SVID = 1'b1, ZCAV = 1'b1, SCFF = 1'b1;

  // DIS OSC L, EXT H and R INIT H left floating (z): the board's pull-ups/downs apply.
  // E1: the crystal oscillator, now outside the sheet
  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));

  rut1 dut (
    .OSC(OSC),
    .DIS_OSC_L(1'bz), .EXT_H(1'bz), .R_INIT_H(1'bz),
    .SVID(SVID), .ZCAV(ZCAV), .SCFF(SCFF),
    .B_OSC_A(B_OSC_A), .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .TJ(TJ),
    .T2H(T2H), .EN_CYCLE_L(EN_CYCLE_L),
    .HORIZ_L(HORIZ_L), .SYNC_L(SYNC_L), .H_FLY_H(H_FLY_H), .VERT_H(VERT_H),
    .TSC_L(TSC_L), .AUTO_INC_X_H(AUTO_INC_X_H), .VSR_LD_H(VSR_LD_H),
    .CURSOR_LD_H(CURSOR_LD_H), .CFF_L(CFF_L), .HZ60_J(HZ60_J),
    .B9600(B9600), .B4800(B4800), .B2400(B2400), .B1200(B1200), .B600(B600),
    .B300(B300), .B150(B150), .B110(B110), .B75(B75),
    .INIT_H(INIT_H), .INIT_L(INIT_L), .BINIT_L(BINIT_L)
  );

  // A second board strapped for 50 Hz (W7 inserted): only its frame rate is checked.
  wire VERT50, INIT50;
  rut1 #(.W7(1)) dut50 (.OSC(OSC),.DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .VERT_H(VERT50), .INIT_H(INIT50));
  pmeter m_v50 (.sig(VERT50), .en(!INIT50));

  // ---- period meters: average time between rising edges after reset
  pmeter m_osc (.sig(B_OSC_A), .en(!INIT_H));
  pmeter m_enc (.sig(EN_CYCLE_L), .en(!INIT_H));
  pmeter m_hor (.sig(HORIZ_L), .en(!INIT_H));
  pmeter m_b96 (.sig(B9600), .en(!INIT_H));
  pmeter m_b48 (.sig(B4800), .en(!INIT_H));
  pmeter m_b24 (.sig(B2400), .en(!INIT_H));
  pmeter m_b12 (.sig(B1200), .en(!INIT_H));
  pmeter m_b6 (.sig(B600), .en(!INIT_H));
  pmeter m_b3 (.sig(B300), .en(!INIT_H));
  pmeter m_b15 (.sig(B150), .en(!INIT_H));
  pmeter m_b11 (.sig(B110), .en(!INIT_H));
  pmeter m_b75 (.sig(B75), .en(!INIT_H));
  pmeter m_vert (.sig(VERT_H), .en(!INIT_H));
  // TSC also rises once when INIT is released; meter it from 5 ms on.
  reg late = 1'b0;
  initial #5_000_000 late = 1'b1;
  pmeter m_tsc (.sig(TSC_L), .en(late));
  pmeter m_sync (.sig(SYNC_L), .en(!INIT_H));

  task show(input [8*3-1:0] nm, input [17:0] w);
    reg [8*18-1:0] str; integer j;
    begin
      for (j = 0; j < 18; j = j + 1) str[8*(17-j) +: 8] = w[j] ? "1" : ".";
      $display("  %s %s", nm, str);
    end
  endtask

  task expect_period(input [8*12-1:0] name, input real got_ns, input real want_ns, input real tol);
    begin
      $display("  %-10s %12.3f ns  (want %12.3f)", name, got_ns, want_ns);
      `CHECK(got_ns > want_ns * (1.0 - tol) && got_ns < want_ns * (1.0 + tol), name)
    end
  endtask

  // ---- ring counter: at most one tap low, and 9 dots per ring cycle
  wire [7:0] ring = {dut.ring_h, dut.ring_g, dut.ring_f, dut.ring_e,
                     dut.ring_d, dut.ring_c, dut.ring_b, dut.ring_a};
  integer zeros, i;
  always @(negedge B_OSC_A) if (!INIT_H && m_osc.n > 20) begin
    zeros = 0;
    for (i = 0; i < 8; i = i + 1) if (!ring[i]) zeros = zeros + 1;
    `CHECK(zeros <= 1, "ring counter has more than one zero")
  end

  // ---- time states: record the sequence over two ring cycles
  // Each state lasts one dot; sample in the middle of the dot (on the falling
  // edge of the clock, outputs settled), compared against the ring/cycle order.
  integer actives;
  always @(negedge B_OSC_A) begin
    actives = TE + TF + TW + TG + TH + TJ;
    if (!INIT_H && m_osc.n > 40) `CHECK(actives <= 1, "two time states active at once")
  end

  // Sequence check: starting at the dot where TE is high, the 18-dot window must be
  // TE TF - - - - TW - -  | - - TG TH - TJ - - -   (state numbers 1,2,7 then 3,4,6)
  reg [17:0] te_w, tf_w, tw_w, tg_w, th_w, tj_w, t2_w;
  integer k;
  initial begin
    @(negedge INIT_H);
    repeat (100) @(negedge B_OSC_A);
    while (!TE) @(negedge B_OSC_A);
    for (k = 0; k < 18; k = k + 1) begin
      te_w[k] = TE; tf_w[k] = TF; tw_w[k] = TW; tg_w[k] = TG; th_w[k] = TH; tj_w[k] = TJ; t2_w[k] = T2H;
      @(negedge B_OSC_A);
    end
    $display("  dots 0..17 left to right, dot 0 = TE");
    show("TE ", te_w); show("TF ", tf_w); show("TW ", tw_w);
    show("TG ", tg_w); show("TH ", th_w); show("TJ ", tj_w); show("T2H", t2_w);
    // relative to TE (ring state 1 of the first cycle; cycle is 9 dots)
    `CHECK(te_w == 18'b1,            "TE position")
    `CHECK(tf_w == 18'b1 << 1,       "TF one dot after TE")
    `CHECK(tw_w == 18'b1 << 6,       "TW at state 7")
    `CHECK(tg_w == 18'b1 << (9+2),   "TG at state 3 of second cycle")
    `CHECK(th_w == 18'b1 << (9+3),   "TH at state 4 of second cycle")
    `CHECK(tj_w == 18'b1 << (9+5),   "TJ at state 6 of second cycle")
    `CHECK(t2_w == ((18'b1 << 1) | (18'b1 << 10)), "T2H at state 2 of both cycles")
  end

  // ---- SYNC pulse width and H FLY duty
  real sync_fall = 0, sync_w = 0, hfly_rise = 0, hfly_w = 0;
  always @(negedge SYNC_L) sync_fall = $realtime;
  always @(posedge SYNC_L) if (sync_fall > 0) sync_w = $realtime - sync_fall;
  always @(posedge H_FLY_H) hfly_rise = $realtime;
  always @(negedge H_FLY_H) if (hfly_rise > 0) hfly_w = $realtime - hfly_rise;

  // ---- reset
  initial begin
    #100;
    `CHECK(INIT_H === 1'b1 && INIT_L === 1'b0 && BINIT_L === 1'b0, "INIT asserted at power-up")
    @(negedge INIT_H);
    #100;
    $display("  INIT released at %0t", $time);
    `CHECK(INIT_L === 1'b1 && BINIT_L === 1'b1, "INIT L / B INIT L released")
    `CHECK(HZ60_J === 1'b1, "60HJ high with W7 out")
  end

  // ---- video path. One character = one ring cycle (9 dots, 651 ns).
  // SVID sets the video latch: one VSR LD and one AUTO INC X per character
  // outside H FLY. SCFF turns the loads into CURSOR LD. ZCAV clears both.
  localparam real CHAR = 1000.0 / 13.824 * 9;
  integer n_vsr = 0, n_cur = 0, n_inc = 0;
  always @(posedge VSR_LD_H)     n_vsr = n_vsr + 1;
  always @(posedge CURSOR_LD_H)  n_cur = n_cur + 1;
  always @(posedge AUTO_INC_X_H) n_inc = n_inc + 1;
  initial begin
    #3_000_000;
    // The cursor latch has no INIT: like the microcode, clear it with ZCAV first.
    @(posedge TE); ZCAV = 1'b0; @(posedge TF); ZCAV = 1'b1;
    @(negedge H_FLY_H); #2000;                       // into the active line
    n_vsr = 0; n_cur = 0; n_inc = 0;
    #(CHAR * 10);
    `CHECK(n_vsr == 0 && n_inc == 0, "no loads before SVID")
    @(posedge TE); SVID = 1'b0; @(posedge TF); SVID = 1'b1;
    #(CHAR * 2); n_vsr = 0; n_inc = 0;
    #(CHAR * 20);
    $display("  after SVID: %0d VSR LD, %0d AUTO INC X in 20 characters", n_vsr, n_inc);
    `CHECK(n_vsr >= 19 && n_vsr <= 21, "one VSR LD per character")
    `CHECK(n_inc >= 19 && n_inc <= 21, "one AUTO INC X per character")
    `CHECK(n_cur == 0, "no CURSOR LD without SCFF")
    n_cur = 0;
    @(posedge TE); SCFF = 1'b0; @(posedge TF); SCFF = 1'b1;
    #(CHAR * 2); n_vsr = 0;
    #(CHAR * 5);
    `CHECK(n_cur == 1 && CURSOR_LD_H === 1'b1 && CFF_L === 1'b0, "SCFF sets CFF and CURSOR LD")
    `CHECK(n_vsr == 0, "no VSR LD while CFF is set")
    @(posedge TE); ZCAV = 1'b0; @(posedge TF); ZCAV = 1'b1;
    #(CHAR * 2); n_vsr = 0; n_inc = 0;
    #(CHAR * 10);
    `CHECK(CFF_L === 1'b1 && CURSOR_LD_H === 1'b0, "ZCAV clears CFF")
    `CHECK(n_vsr == 0 && n_inc == 0, "ZCAV stops the loads")
    @(posedge TE); SVID = 1'b0; @(posedge TF); SVID = 1'b1;
    @(posedge H_FLY_H); #(CHAR * 2); n_vsr = 0; n_inc = 0;
    #(CHAR * 12);
    `CHECK(n_vsr == 0 && n_inc == 0, "no loads during H FLY")
    @(negedge H_FLY_H); #(CHAR * 2); n_vsr = 0;
    #(CHAR * 10);
    `CHECK(n_vsr >= 9, "loads resume after H FLY while the latch is set")
  end

  // ---- run long enough for 3 frames (the first frame ends 25 ms after reset)
  initial begin
    #60_000_000;
    $display("  periods after reset:");
    expect_period("dot clock",  m_osc.period,   1000.0/13.824,     0.001);
    expect_period("EN CYCLE",   m_enc.period,   1000.0/13.824*18,  0.001);
    expect_period("B9600 x16",  m_b96.period,   1.0e9/153600,      0.001);
    expect_period("HORIZ",      m_hor.period,   1.0e9/15360,       0.01);
    expect_period("B4800 x16",  m_b48.period,   1.0e9/76800,       0.01);
    expect_period("B2400 x16",  m_b24.period,   1.0e9/38400,       0.01);
    expect_period("B1200 x16",  m_b12.period,   1.0e9/19200,       0.01);
    expect_period("B600 x16",   m_b6.period,    1.0e9/9600,        0.01);
    expect_period("B300 x16",   m_b3.period,    1.0e9/4800,        0.01);
    expect_period("B150 x16",   m_b15.period,   1.0e9/2400,        0.01);
    expect_period("B110 x16",   m_b11.period,   1.0e9/(19200.0/11),      0.01);
    expect_period("B75 x16",    m_b75.period,   1.0e9/1200,        0.01);
    expect_period("VERT",       m_vert.period, 1.0e9/60,         0.01);
    expect_period("VERT 50Hz",  m_v50.period, 1.0e9/50,          0.01);
    expect_period("TSC",        m_tsc.period,   1.0e9/60,          0.01);
    expect_period("SYNC",       m_sync.period, 1.0e9/15360,      0.01);
    $display("  SYNC L low %0.1f ns, H FLY H high %0.1f ns", sync_w, hfly_w);
    `CHECK(sync_w > 3000 && sync_w < 7000, "SYNC pulse width 3-7 us")
    `CHECK(hfly_w > 5000 && hfly_w < 30000, "H FLY width plausible")
    `CHECK(m_vert.n >= 2, "VERT H pulses")
    `DONE("tb_rut1")
  end
endmodule

module pmeter (input wire sig, input wire en);
  real t0 = 0, t1 = 0, period = 0;
  integer n = 0;
  always @(posedge sig) if (en) begin
    if (n == 0) t0 = $realtime;
    t1 = $realtime;
    n = n + 1;
    if (n > 1) period = (t1 - t0) / (n - 1);
  end
endmodule

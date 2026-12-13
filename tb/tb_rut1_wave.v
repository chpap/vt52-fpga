// tb_rut1_wave -- runs the RUT1 sheet and writes a waveform file for GTKWave.
//
//   make wave                      -> build/rut1.vcd  (2 ms, every net)
//   make wave WAVE_ARGS="+ms=40"   -> run 40 ms (two 60 Hz frames + start-up)
//   make wave WAVE_ARGS="+ports"   -> only the sheet's connector signals
//   make wave WAVE_FMT=fst         -> build/rut1.fst, far smaller for long runs
//   gtkwave build/rut1.vcd tb/rut1.gtkw
//
// Plusargs: +ms=<n> run time in ms (default 2), +ports (dump only the ports),
//           +from_us=<n> start dumping at n us (default 0), +file=<path>.
// The stimulus sets the video latch on a line, sets and clears the cursor
// flip-flop, and clears video again, so VSR LD / AUTO INC X / CURSOR LD show up.
`timescale 1ns/1ps
module tb_rut1_wave;
  wire B_OSC_A, TE, TF, TW, TG, TH, TJ, T2H, EN_CYCLE_L;
  wire HORIZ_L, SYNC_L, H_FLY_H, VERT_H, TSC_L, AUTO_INC_X_H, VSR_LD_H, CURSOR_LD_H, CFF_L, HZ60_J;
  wire B9600, B4800, B2400, B1200, B600, B300, B150, B110, B75;
  wire INIT_H, INIT_L, BINIT_L;
  reg  SVID = 1'b1, ZCAV = 1'b1, SCFF = 1'b1;
  reg  R_INIT_H = 1'b0, DIS_OSC_L = 1'b1, EXT_H = 1'b1;

  // E1: the crystal oscillator, now outside the sheet
  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));

  rut1 dut (
    .OSC(OSC),
    .DIS_OSC_L(DIS_OSC_L), .EXT_H(EXT_H), .R_INIT_H(R_INIT_H),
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

  // Handy grouped views of the ring counter and E27 state.
  wire [7:0] ring = {dut.ring_h, dut.ring_g, dut.ring_f, dut.ring_e,
                     dut.ring_d, dut.ring_c, dut.ring_b, dut.ring_a};
  wire [3:0] e27  = {dut.e27_qd, dut.e27_qc, dut.e27_qb, dut.e27_qa};
  wire [3:0] e18  = {dut.e18_qd, dut.e18_qc, dut.e18_qb, dut.e18_qa};
  wire [3:0] e5   = {dut.e5_qd,  dut.e5_qc,  dut.e5_qb,  dut.e5_qa};

  localparam real CHAR = 1000.0 / 13.824 * 9;    // one ring cycle, 651 ns
  integer ms, from_us;
  reg [8*64-1:0] file;

  initial begin
    if (!$value$plusargs("ms=%d", ms)) ms = 2;
    if (!$value$plusargs("from_us=%d", from_us)) from_us = 0;
    if (!$value$plusargs("file=%s", file)) file = "../build/rut1.vcd";
    $dumpfile(file);
    if ($test$plusargs("ports")) $dumpvars(1, tb_rut1_wave);
    else                         $dumpvars(0, tb_rut1_wave);
    if (from_us > 0) begin $dumpoff; #(from_us * 1000.0); $dumpon; end
  end

  initial begin
    #(ms * 1_000_000.0);
    $dumpflush;
    $display("tb_rut1_wave: wrote %0s, %0d ms", file, ms);
    $finish;
  end

  // ---- stimulus, after reset and a few lines
  initial begin
    @(negedge INIT_H);
    #200_000;
    // clear the cursor latch (it has no INIT on the real board)
    @(posedge TE); ZCAV = 1'b0; @(posedge TF); ZCAV = 1'b1;
    // start video in the active part of a line
    @(negedge H_FLY_H); #(CHAR * 4);
    @(posedge TE); SVID = 1'b0; @(posedge TF); SVID = 1'b1;
    // cursor at character 20
    #(CHAR * 16);
    @(posedge TE); SCFF = 1'b0; @(posedge TF); SCFF = 1'b1;
    #(CHAR * 4);
    // clear cursor and video, then restart video for the next lines
    @(posedge TE); ZCAV = 1'b0; @(posedge TF); ZCAV = 1'b1;
    #(CHAR * 4);
    @(posedge TE); SVID = 1'b0; @(posedge TF); SVID = 1'b1;
    // a remote reset pulse near the end of the default 2 ms window
    #1_000_000;
    R_INIT_H = 1'b1; #5000; R_INIT_H = 1'b0;
  end
endmodule

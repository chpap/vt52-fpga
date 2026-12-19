// tb_vt52_sync -- the synchronous top level (vt52_sync, one 27.648 MHz clock)
// against the asynchronous one (vt52, per-chip clocks), side by side with the
// same inputs, both running the real microcode. The two run on different
// clocks, so the test compares what happens, in order, rather than cycle by
// cycle:
//   - at every instruction (TE): PC, ROM bits, AC, X, X8, Y, B, mode
//   - every RAM write: address and data
//   - the number of scan lines and of video dots shifted out (VID Z H), and the
//     9600 and 110 baud clock periods
// tb_vt52_sync_alt.v runs the same test with the other level on the jump
// condition inputs (CSF, CCF, KEY UP).
`ifndef ALT
`define CSF_INIT 1'b0
`define KEY_INIT 1'b1
`define TB_NAME "tb_vt52_sync"
`endif
`ifndef BRAM_TB
`define BRAM_TB 0
`endif
`ifndef MS
`define MS 25
`endif
`timescale 1ns/1ps
module tb_vt52_sync;
  `include "check.vh"

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;

  // ---- shared inputs
  reg CSF_L = `CSF_INIT, CCF_L = `CSF_INIT, KEY_UP_H = `KEY_INIT;

  // ---- async reference
  wire [9:0] a_pc;  wire [7:0] a_rom;  wire [6:0] a_ac, a_x, a_di;  wire [4:0] a_y, a_b;
  wire a_te, a_horiz, a_x8, a_mode1_l, a_ld_ram_l, a_vid, a_init_l;
  tri1 a_ctrl_key_l;
  vt52 #(.KB(0)) A (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .TE(a_te), .HORIZ_L(a_horiz), .INIT_L(a_init_l), .VID_Z_H(a_vid),
    .CSF_L(CSF_L), .CCF_L(CCF_L), .COP_L(1'bz), .KEY_UP_H(KEY_UP_H),
    .AC(a_ac), .DI(a_di), .B(a_b), .X(a_x), .Y(a_y), .X8(a_x8),
    .MODE1_L(a_mode1_l), .DP2_LD_RAM_L(a_ld_ram_l),
    .A(a_rom[7]), .BB(a_rom[6]), .BC(a_rom[5]), .D(a_rom[4]), .E(a_rom[3]),
    .F(a_rom[2]), .G(a_rom[1]), .H(a_rom[0]),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(a_ctrl_key_l), .BRK_KEY_L(1'b1), .PC(a_pc)
  );

  // ---- sync version
  wire [9:0] s_pc;  wire [7:0] s_rom;  wire [6:0] s_ac, s_x, s_di;  wire [4:0] s_y, s_b;
  wire s_te, s_horiz, s_x8, s_mode1_l, s_ld_ram_l, s_vid, s_init_l;
  vt52_sync #(.KB(0), .BRAM(`BRAM_TB)) S (
    .CLK(CLK), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .TE(s_te), .HORIZ_L(s_horiz), .INIT_L(s_init_l), .VID_Z_H(s_vid),
    .CSF_L(CSF_L), .CCF_L(CCF_L), .COP_L(1'b1), .KEY_UP_H(KEY_UP_H),
    .AC(s_ac), .DI(s_di), .B(s_b), .X(s_x), .Y(s_y), .X8(s_x8),
    .MODE1_L(s_mode1_l), .DP2_LD_RAM_L(s_ld_ram_l),
    .A(s_rom[7]), .BB(s_rom[6]), .BC(s_rom[5]), .D(s_rom[4]), .E(s_rom[3]),
    .F(s_rom[2]), .G(s_rom[1]), .H(s_rom[0]),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1), .PC(s_pc)
  );

  // ---- baud clocks (internal nets)
  wire a_b9600 = A.b9600, s_b9600 = S.b9600, a_b110 = A.b110, s_b110 = S.b110;
  realtime ta96 = 0, ts96 = 0, ta110 = 0, ts110 = 0;
  real pa96 = 0, ps96 = 0, pa110 = 0, ps110 = 0;
  always @(posedge a_b9600) begin if (ta96 > 0) pa96 = $realtime - ta96; ta96 = $realtime; end
  always @(posedge s_b9600) begin if (ts96 > 0) ps96 = $realtime - ts96; ts96 = $realtime; end
  always @(posedge a_b110)  begin if (ta110 > 0) pa110 = $realtime - ta110; ta110 = $realtime; end
  always @(posedge s_b110)  begin if (ts110 > 0) ps110 = $realtime - ts110; ts110 = $realtime; end

  // ---- instruction streams: state a little after each TE
  localparam N = 32768;
  localparam W = 10 + 8 + 7 + 7 + 1 + 5 + 5 + 1;
  reg [W-1:0] la [0:N-1], ls [0:N-1];
  integer na = 0, ns = 0, nh_a = 0, nh_s = 0, nv_a = 0, nv_s = 0;
  always @(posedge a_te) #30 if (a_init_l === 1'b1 && na < N) begin
    la[na] = {a_pc, a_rom, a_ac, a_x, a_x8, a_y, a_b, a_mode1_l}; na = na + 1; end
  always @(posedge s_te) #30 if (s_init_l === 1'b1 && ns < N) begin
    ls[ns] = {s_pc, s_rom, s_ac, s_x, s_x8, s_y, s_b, s_mode1_l}; ns = ns + 1; end
  always @(negedge a_horiz) nh_a = nh_a + 1;
  always @(negedge s_horiz) nh_s = nh_s + 1;
  always @(posedge a_vid) nv_a = nv_a + 1;
  always @(posedge s_vid) nv_s = nv_s + 1;

  // ---- RAM write streams: address (MAME order) and data, at the end of LD RAM L
  wire [9:0] a_ra = A.DP1.ra, s_ra = S.DP1.ra;
  reg [17:0] wa [0:N-1], ws [0:N-1];
  integer nwa = 0, nws = 0;
  always @(posedge a_ld_ram_l) if (nwa < N) begin
    wa[nwa] = {A.dp3_page1_sel_l, a_ra, a_di}; nwa = nwa + 1; end
  always @(posedge s_ld_ram_l) if (nws < N) begin
    ws[nws] = {S.dp3_page1_sel_l, s_ra, s_di}; nws = nws + 1; end

  // Text on both screens, so that the video comparison sees characters
  // (the firmware has cleared the screen by then).
  `include "fill_screen.vh"
  `FILL_SCREEN_TASK(fill_a, A)
  `FILL_SCREEN_TASK_SYNC(fill_s, S)
  initial begin #(15_000_000); fill_a; fill_s; end

  integer i, off, best, nmis, nwmis, n, first;
  initial begin
    #(`MS * 1_000_000);
    // The two resets end at slightly different times, and the async board
    // starts with unknown latches: line the streams up on the first stretch
    // of matching PCs, then compare entry by entry.
    best = -99; first = 0;
    for (first = 2; first < 200 && best == -99; first = first + 1)
      for (off = -3; off <= 3 && best == -99; off = off + 1)
        if (first + off >= 0 && la[first + off] === ls[first] && la[first + off + 1] === ls[first + 1]
            && la[first + off + 2] === ls[first + 2])
          best = off;
    first = first - 1;
    `CHECK(best != -99, "instruction streams line up")
    nmis = 0;
    for (i = first; i < ns - 2 && i + best < na - 2; i = i + 1)
      if (la[i + best] !== ls[i]) begin
        nmis = nmis + 1;
        if (nmis <= 5) $display("    #%0d: async %h | sync %h", i, la[i + best], ls[i]);
      end
    $display("  %0d / %0d instructions compared from #%0d (offset %0d), %0d mismatches, PC now %o",
             i - first, ns, first, best, nmis, s_pc);
    `CHECK(ns > 15000 && nmis == 0, "PC, ROM, AC, X, Y, B, mode streams match")
    // writes: line up on the first matching run of three
    best = -99;
    for (off = -8; off <= 8 && best == -99; off = off + 1)
      if (8 + off >= 0 && wa[8 + off] === ws[8] && wa[9 + off] === ws[9] && wa[10 + off] === ws[10])
        best = off;
    nwmis = 0; n = 0;
    for (i = 8; i < nws - 1 && i + best < nwa - 1; i = i + 1) begin
      n = n + 1;
      if (wa[i + best] !== ws[i]) begin
        nwmis = nwmis + 1;
        if (nwmis <= 5) $display("    write #%0d: async %h | sync %h", i, wa[i + best], ws[i]);
      end
    end
    $display("  %0d RAM writes compared (offset %0d), %0d mismatches", n, best, nwmis);
    `CHECK(best != -99 && n > 1000 && nwmis == 0, "RAM write streams match")
    $display("  lines %0d / %0d, video dots %0d / %0d, 9600 period %.1f / %.1f ns, 110 period %.0f / %.0f ns",
             nh_a, nh_s, nv_a, nv_s, pa96, ps96, pa110, ps110);
    `CHECK(nh_s >= nh_a - 1 && nh_s <= nh_a + 1, "same number of scan lines")
    `CHECK(nv_a > 500 && nv_s > nv_a * 0.99 && nv_s < nv_a * 1.01, "same video output")
    `CHECK(ps96 > pa96 * 0.97 && ps96 < pa96 * 1.03, "9600 baud period")
    `CHECK(ps110 > pa110 * 0.97 && ps110 < pa110 * 1.03, "110 baud period")
    `DONE(`TB_NAME)
  end
endmodule

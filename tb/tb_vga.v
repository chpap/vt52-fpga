// tb_vga -- vt52_sync with the VGA line doubler (rtl/video/vga_doubler.v).
// Checks the output timing (H about 30.72 kHz, V = the VT52 frame rate, sync
// widths) and that every VT52 line comes out twice: the two output lines
// shown during VT52 line N+1 must have the same lit pixels as VT52 line N,
// in the same places (compared as a per-line signature). The screen RAM is
// filled with text at 35 ms, so the last frames carry real characters.
`timescale 1ns/1ps
`ifndef MS
`define MS 60
`endif
module tb_vga;
  `include "check.vh"

  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;

  wire SYNC_L, VERT_H, VID, H_FLY_H;
  wire [6:0] AC;
  tri1 s_ps2_clk, s_ps2_data;                     // idle PS/2 lines (pull-ups)
  vt52_sync S (
    .CLK(CLK), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'b1), .KEY_UP_H(1'b1),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    .SYNC_L(SYNC_L), .VERT_H(VERT_H), .VID_Z_H(VID), .H_FLY_H(H_FLY_H), .AC(AC),
    .PS2_CLK(s_ps2_clk), .PS2_DATA(s_ps2_data)
  );

  wire VGA_VID, VGA_HS, VGA_VS;
  vga_doubler D (.CLK(CLK), .VID(VID), .SYNC_L(SYNC_L), .VERT_H(VERT_H), .H_FLY_H(H_FLY_H),
                 .VGA_VID(VGA_VID), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS));

  // ---- input lines: lit dots (blanked as the doubler does) and a position signature
  integer in_n = 0, in_sig = 0, dot = 0, last_in_n = 0, last_in_sig = 0, nin = 0, last_len = 0, prev_len = 0;
  reg     sq = 1'b1;
  always @(posedge CLK) begin
    if (sq && !SYNC_L) begin
      prev_len = last_len; last_len = dot;
      last_in_n = in_n; last_in_sig = in_sig; in_n = 0; in_sig = 0; dot = 0; nin = nin + 1;
    end else if (D.dot_ce) begin
      if (VID & SYNC_L & ~H_FLY_H) begin in_n = in_n + 1; in_sig = in_sig + dot * dot; end
      dot = dot + 1;
    end
    sq = SYNC_L;
  end

  // ---- output lines, split at the falling edge of VGA HS (active low)
  integer out_n = 0, out_sig = 0, px = 0, nout = 0, nlit = 0, nout0 = 0, nin0 = 0;
  integer o_n [0:1], o_sig [0:1];
  reg     hq = 1'b1;
  realtime th = 0, ph = 0, ths = 0, wh = 0, tv = 0, pv = 0;
  integer nbad = 0, npair = 0, nskip = 0;
  always @(posedge CLK) begin
    if (hq && !VGA_HS) begin
      o_n[0] = o_n[1]; o_sig[0] = o_sig[1];
      o_n[1] = out_n;  o_sig[1] = out_sig;
      out_n = 0; out_sig = 0; px = 0; nout = nout + 1;
      if (th > 0) ph = $realtime - th;
      th = $realtime;
    end else begin
      if (VGA_VID) begin out_n = out_n + 1; out_sig = out_sig + px * px; end
      px = px + 1;
    end
    if (!hq && VGA_HS) wh = $realtime - th;
    hq = VGA_HS;
  end
  always @(negedge VGA_VS) begin if (tv > 0) pv = $realtime - tv; tv = $realtime; end

  // At each VT52 line start, the two output lines just finished show the VT52
  // line before the one that just ended: same number of lit dots, and the two
  // copies identical (same signature of pixel positions).
  integer prev_n = 0, prev_sig = 0;
  always @(negedge SYNC_L) begin
    #300;                              // the doubler restarts its line 2 CLK later
    // Once per frame (TSC) the VT52 cuts a line short; the output lines around
    // it are irregular and are not compared.
    if (nin > 40 && $realtime > 5e6 && (last_len < 880 || prev_len < 880)) nskip = nskip + 1;
    else if (nin > 40 && $realtime > 5e6) begin
      npair = npair + 1;
      if (prev_n > 0) nlit = nlit + 1;
      if (o_n[0] !== prev_n || o_n[1] !== prev_n || o_sig[0] !== o_sig[1]) begin
        nbad = nbad + 1;
        if (nbad <= 5) $display("    line %0d: VT52 %0d dots, VGA %0d and %0d", nin, prev_n, o_n[0], o_n[1]);
      end
    end
    prev_n = last_in_n; prev_sig = last_in_sig;
  end

  // Text on the screen: fill the RAM once the firmware has cleared it.
  `include "fill_screen.vh"
  `FILL_SCREEN_TASK_SYNC(fill, S)
  initial #(35_000_000) fill;

  initial begin
    #(5_000_000); nout0 = nout; nin0 = nin;
    #(`MS * 1_000_000 - 5_000_000);
    $display("  VT52 lines %0d, VGA lines %0d; VGA H period %.2f us (%.2f kHz), sync %.2f us; V period %.2f ms",
             nin, nout, ph / 1000.0, 1e6 / ph, wh / 1000.0, pv / 1e6);
    $display("  %0d VT52 lines compared with their two VGA lines (%0d with lit dots), %0d mismatches; %0d short-line pairs skipped",
             npair, nlit, nbad, nskip);
    `CHECK(ph > 32400 && ph < 32700, "VGA H period 32.55 us")
    `CHECK(wh > 2400 && wh < 2700, "VGA H sync 2.55 us")
    `CHECK(pv > 16.5e6 && pv < 16.8e6, "VGA V period 16.67 ms")
    `CHECK(nout - nout0 >= 2 * (nin - nin0) - 2 && nout - nout0 <= 2 * (nin - nin0) + 2, "two VGA lines per VT52 line")
    `CHECK(npair > 300 && nlit > 50 && nbad == 0, "every VT52 line shown twice")
    `DONE("tb_vga")
  end
endmodule

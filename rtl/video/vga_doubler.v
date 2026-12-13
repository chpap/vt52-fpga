// vga_doubler.v -- line doubler (scan doubler) for the VT52 video, FPGA only.
//
// The VT52 draws 15.36 kHz lines of 900 dots at 13.824 MHz, 60 Hz frames of
// 256 lines (50 Hz: 307). A VGA monitor wants about 31 kHz. This module
// writes each VT52 line into one half of a 2 x 1024 x 1 line buffer at the dot
// rate and reads the other half (the previous line) twice at CLK, the 2 x dot
// clock, so every VT52 line becomes two lines of 900 pixels:
//   horizontal 30.72 kHz, pixel clock 27.648 MHz, 720 visible pixels
//   vertical   unchanged (60 Hz), 512 lines per frame (614 at 50 Hz)
// The output sync pulse is the VT52's sync width counted in dots and replayed
// in pixels (5.1 us -> 2.55 us). Vertical sync is the VT52's VERT H, retimed to
// the output line starts. The line length and sync width are measured on the
// incoming video, so 50 Hz units and other jumper settings work unchanged.
// Once per frame (TSC, during vertical sync) the VT52 cuts one line short;
// that line does not change the measured length.
//
// Video is blanked during horizontal sync and flyback (H FLY H), so the
// monitor sees black on its porches.
//
// Most VGA monitors lock to 30.72 kHz / 60 Hz; it is a little slower than
// the 31.47 kHz of 640x480.

`timescale 1ns/1ps

module vga_doubler #(
  parameter HS_NEG = 1,                 // 1 = output H sync active low (as 640x480)
  parameter VS_NEG = 1                  // 1 = output V sync active low (as 640x480)
) (
  input  wire CLK,                      // 2 x dot clock (27.648 MHz), as vt52_sync
  input  wire VID,                      // VID Z H: high = lit dot
  input  wire SYNC_L,                   // VT52 horizontal sync (low = sync)
  input  wire VERT_H,                   // VT52 vertical sync (high = sync)
  input  wire H_FLY_H,                  // VT52 horizontal flyback (blank)
  output reg  VGA_VID = 1'b0,           // high = lit pixel
  output reg  VGA_HS  = 1'b0,
  output reg  VGA_VS  = 1'b0
);

  // ---------------------------------------------------------------- write side (dot rate)
  reg        dot_ce = 1'b0;             // every other CLK
  reg        sync_q = 1'b1;
  reg        wbank  = 1'b0;
  reg  [9:0] wcnt   = 10'd0;
  reg  [9:0] line_len = 10'd900;        // dots per VT52 line (measured)
  reg  [9:0] hs_cnt = 10'd0;
  reg  [9:0] hs_len = 10'd70;           // dots of VT52 sync (measured)
  wire       hs_start = sync_q & ~SYNC_L;

  reg mem [0:2047];

  always @(posedge CLK) begin
    dot_ce <= ~dot_ce;
    sync_q <= SYNC_L;
    if (hs_start) begin
      wbank    <= ~wbank;
      if (wcnt >= 10'd800) line_len <= wcnt;   // ignore the short line at TSC
      wcnt     <= 10'd0;
      hs_cnt   <= 10'd0;
    end else if (dot_ce) begin
      mem[{wbank, wcnt}] <= VID & SYNC_L & ~H_FLY_H;
      if (wcnt != 10'h3FF) wcnt <= wcnt + 10'd1;
      if (!SYNC_L) hs_cnt <= hs_cnt + 10'd1;
    end
    if (!sync_q && SYNC_L) hs_len <= hs_cnt;
  end

  // ---------------------------------------------------------------- read side (CLK rate)
  reg        rbank = 1'b1;
  reg  [9:0] rcnt  = 10'd0;
  reg        vs_l  = 1'b0;              // VERT H at the start of the output line
  reg        rd    = 1'b0;
  reg        hs_a  = 1'b0, vs_a = 1'b0;

  always @(posedge CLK) begin
    if (hs_start) begin
      rcnt  <= 10'd0;
      rbank <= wbank;                   // the line that has just been written
    end else
      rcnt  <= (rcnt >= line_len - 10'd1) ? 10'd0 : rcnt + 10'd1;
    if (rcnt == 10'd0) vs_l <= VERT_H;
    // one CLK of read latency: sync goes through the same stage
    rd      <= mem[{rbank, rcnt}];
    hs_a    <= (rcnt < hs_len);
    vs_a    <= vs_l;
    VGA_VID <= rd & ~hs_a;
    VGA_HS  <= hs_a ^ HS_NEG[0];
    VGA_VS  <= vs_a ^ VS_NEG[0];
  end

endmodule

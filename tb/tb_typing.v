`timescale 1ns/1ps
// tb_typing -- typing on a PS/2 keyboard reaches the screen: keyboard sheet
// (kb.v / kb_sync.v) -> KEY UP H -> microcode keyboard scan -> UART (S1 = 1,
// off-line: the transmitter loops back into the receiver) -> screen RAM ->
// character generator. Async vt52 (A) and vt52_sync (S) share the PS/2 lines.
// Types "Hi, VT52" (Shift held for the capitals) and checks that some scan
// line of each machine loads those codes, in order, into the video shift
// register. Writes A's frame to build/typing.pbm.
`ifndef MS
`define MS 520
`endif
module tb_typing;
  `include "check.vh"
  localparam [8*8:1] MSG = "Hi, VT52";

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;
  reg  ps2c = 1'b1, ps2d = 1'b1;
  tri1 PS2_CLK, PS2_DATA;
  assign PS2_CLK  = ps2c ? 1'bz : 1'b0;
  assign PS2_DATA = ps2d ? 1'bz : 1'b0;

  wire [6:0] a_ac, a_do, s_ac, s_do;
  wire a_bosc, a_ld, a_vid, a_sync, a_vert, s_bosc, s_ld, s_sync;
  tri1 a_ctrl;
  vt52 #(.S1(1), .S2(7)) A (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'bz), .KEY_UP_H(1'b1),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(a_ctrl), .BRK_KEY_L(1'b1),
    .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
    .B_OSC_A(a_bosc), .VSR_LD_H(a_ld), .VID_Z_H(a_vid), .SYNC_L(a_sync), .VERT_H(a_vert),
    .AC(a_ac), .DO(a_do)
  );
  vt52_sync #(.S1(1), .S2(7)) S (
    .CLK(CLK), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'b1), .KEY_UP_H(1'b1),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
    .B_OSC_A(s_bosc), .VSR_LD_H(s_ld), .SYNC_L(s_sync),
    .AC(s_ac), .DO(s_do)
  );

  // ---- PS/2 keyboard: data changes while the clock is high
  task ps2_byte(input [7:0] c);
    integer i; reg [10:0] f;
    begin
      f = {1'b1, ~^c, c, 1'b0};
      for (i = 0; i < 11; i = i + 1) begin
        ps2d = f[i]; #20000; ps2c = 1'b0; #40000; ps2c = 1'b1; #20000;
      end
      ps2d = 1'b1; #200000;
    end
  endtask
  // press and release one key, held for HOLD ns
  localparam HOLD = 25_000_000;
  task tap(input [7:0] c); begin ps2_byte(c); #(HOLD); ps2_byte(8'hF0); ps2_byte(c); #(HOLD); end endtask

  // ---- codes loaded into the shift register, per scan line
  reg [8*80:1] a_line = 0, s_line = 0;
  integer a_n = 0, s_n = 0, a_hits = 0, s_hits = 0;
  function has_msg(input [8*80:1] l, input integer n);
    integer p; begin
      has_msg = 0;
      for (p = 0; p + 8 <= n; p = p + 1) if (l[8*(n-p) -: 64] == MSG) has_msg = 1;
    end
  endfunction
  always @(posedge a_bosc) if (a_ld === 1'b1 && a_n < 80) begin a_line = {a_line[8*79:1], 1'b0, a_do}; a_n = a_n + 1; end
  always @(posedge s_bosc) if (s_ld === 1'b1 && s_n < 80) begin #1; s_line = {s_line[8*79:1], 1'b0, s_do}; s_n = s_n + 1; end
  always @(negedge a_sync) begin if (has_msg(a_line, a_n)) a_hits = a_hits + 1; a_line = 0; a_n = 0; end
  always @(negedge s_sync) begin if (has_msg(s_line, s_n)) s_hits = s_hits + 1; s_line = 0; s_n = 0; end

  // ---- A's screen as a picture: build/serial.pbm
  integer fd = 0, col = 0, row = -1, i2;
  reg     grab = 0;
  reg [899:0] line;
  always @(posedge a_bosc) if (grab && row >= 0 && col < 900) begin line[899 - col] = (a_vid === 1'b1); col = col + 1; end
  always @(negedge a_sync) if (grab) begin
    if (row >= 0) begin
      for (i2 = 899; i2 >= 0; i2 = i2 - 1) $fwrite(fd, "%0d", line[i2]);
      $fwrite(fd, "\n");
    end
    row = row + 1; col = 0; line = 0;
    if (row == 256) begin grab = 0; $fclose(fd); end
  end

  integer k;
  initial begin
    #(60_000_000);
    ps2_byte(8'h12); tap(8'h33); ps2_byte(8'hF0); ps2_byte(8'h12);   // Shift + h
    tap(8'h43); tap(8'h41); tap(8'h29);                                 // i , space
    ps2_byte(8'h12); tap(8'h2A); tap(8'h2C); ps2_byte(8'hF0); ps2_byte(8'h12); // V T
    tap(8'h2E); tap(8'h1E);                                             // 5 2
    a_hits = 0; s_hits = 0;
    @(negedge a_vert); @(negedge a_vert);
    fd = $fopen("../build/typing.pbm", "w");
    $fwrite(fd, "P1\n900 256\n");
    grab = 1;
    #(`MS * 1_000_000 - $realtime);
    $display("  scan lines showing \"%0s\": async %0d, sync %0d", MSG, a_hits, s_hits);
    `CHECK(a_hits >= 10, "typed text shown (async)")
    `CHECK(s_hits >= 10, "typed text shown (sync)")
    `DONE("tb_typing")
  end
endmodule

`timescale 1ns/1ps
// tb_serial -- a line of text sent to the terminal over the serial input ends
// up on the screen, through the TR1402 UART (E44), the microcode and the
// character generator. Async vt52 (A) and vt52_sync (S) run side by side from
// the same line: S1 = 3 (on-line, full duplex), S2 = G (9600 baud), S3 = 1
// (7 data bits + parity), W6 = 0 (even parity).
// REC DATA H is the line after the EIA receiver: low = mark (idle).
// Check: on both machines, some scan line loads the text's codes, in order,
// into the video shift register. Writes A's frame to build/serial.pbm.
`ifndef MS
`define MS 120
`endif
module tb_serial;
  `include "check.vh"
  localparam [8*12:1] MSG = "Hello, VT52!";
  localparam real BIT = 1e9 / 9600;

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;
  reg rec = 1'b0;                                 // REC DATA H (low = mark)

  wire [6:0] a_ac, a_do, s_ac, s_do;
  wire a_bosc, a_ld, a_vid, a_sync, a_vert, s_bosc, s_ld, s_sync;
  tri1 a_ctrl;
  vt52 #(.S1(3), .S2(7)) A (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'bz), .KEY_UP_H(1'b1),
    .REC_DATA_H(rec), .OFF_LINE_L(1'b1), .CTRL_KEY_L(a_ctrl), .BRK_KEY_L(1'b1),
    .B_OSC_A(a_bosc), .VSR_LD_H(a_ld), .VID_Z_H(a_vid), .SYNC_L(a_sync), .VERT_H(a_vert),
    .AC(a_ac), .DO(a_do)
  );
  tri1 s_ps2_clk, s_ps2_data;                     // idle PS/2 lines (pull-ups)
  vt52_sync #(.S1(3), .S2(7)) S (
    .CLK(CLK), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'b1), .KEY_UP_H(1'b1),
    .REC_DATA_H(rec), .OFF_LINE_L(1'b1), .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    .B_OSC_A(s_bosc), .VSR_LD_H(s_ld), .SYNC_L(s_sync),
    .AC(s_ac), .DO(s_do),
    .PS2_CLK(s_ps2_clk), .PS2_DATA(s_ps2_data)
  );

  // ---- serial line: 7 data bits, even parity, 1 stop bit, LSB first
  task send(input [6:0] c);
    integer b;
    begin
      rec = 1'b1; #(BIT);                         // start (space)
      for (b = 0; b < 7; b = b + 1) begin rec = ~c[b]; #(BIT); end
      rec = ~(^c); #(BIT);                        // even parity
      rec = 1'b0; #(2 * BIT);                     // stop, and a gap
    end
  endtask

  // ---- codes loaded into the shift register, per scan line
  reg [8*80:1] a_line = 0, s_line = 0;
  integer a_n = 0, s_n = 0, a_hits = 0, s_hits = 0;
  function has_msg(input [8*80:1] l, input integer n);
    integer p; begin
      has_msg = 0;
      for (p = 0; p + 12 <= n; p = p + 1) if (l[8*(n-p) -: 96] == MSG) has_msg = 1;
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
    for (k = 12; k >= 1; k = k - 1) send(MSG[8*k-1 -: 7]);
    a_hits = 0; s_hits = 0;
    @(negedge a_vert); @(negedge a_vert);
    fd = $fopen("../build/serial.pbm", "w");
    $fwrite(fd, "P1\n900 256\n");
    grab = 1;
    #(`MS * 1_000_000 - $realtime);
    $display("  scan lines showing \"%0s\": async %0d, sync %0d", MSG, a_hits, s_hits);
    `CHECK(a_hits >= 10, "text received and shown (async)")
    `CHECK(s_hits >= 10, "text received and shown (sync)")
    `DONE("tb_serial")
  end
endmodule

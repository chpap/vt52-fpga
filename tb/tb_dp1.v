// tb_dp1 -- DP1 sheet (screen RAM, address mux, memory buffer), async dp1 and
// sync dp1_sync side by side with the same stimulus. Random writes and reads
// through X, Y and the page selects are checked against a reference memory
// addressed as in MAME's vt50.cpp translate_xy(), so the E38/E32 address map
// is checked too (columns 64-79 and the scratchpad rows fold onto Y3 Y2 = 11).
`timescale 1ns/1ps
module tb_dp1;
  `include "check.vh"

  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;

  reg p1_l = 1'b1, p2_l = 1'b1, ld_l = 1'b1, t2h = 1'b0, cur = 1'b0;
  reg [6:0] x = 0, di = 0;
  reg [3:0] y = 0;
  wire [6:0] do_a, do_s;
  wire bc_a, bc_s;

  dp1 A (.DP3_PAGE1_SEL_L(p1_l), .DP3_PAGE2_SEL_L(p2_l), .DP3_X(x), .DP3_Y(y),
         .DP3_CURSOR_H(cur), .DP2_LD_RAM_L(ld_l), .T2H(t2h), .DI(di),
         .DO(do_a), .DP1_B_CURSOR_H(bc_a));
  dp1_sync S (.CLK(CLK), .DP3_PAGE1_SEL_L(p1_l), .DP3_PAGE2_SEL_L(p2_l), .DP3_X(x), .DP3_Y(y),
         .DP3_CURSOR_H(cur), .DP2_LD_RAM_L(ld_l), .T2H(t2h), .DI(di),
         .DO(do_s), .DP1_B_CURSOR_H(bc_s));

  // reference: MAME translate_xy() with a 4-bit Y, plus the page
  reg [6:0] ref_mem [0:2047];
  reg       ref_ok  [0:2047];
  function [9:0] xy (input [6:0] xx, input [3:0] yy);
    if (xx[6] || yy[3:2] == 2'b11)
      xy = {2'b11, yy[1:0], yy[3:2], xx[3:0]};
    else
      xy = {yy, xx[5:0]};
  endfunction

  task wr (input pg, input [6:0] xx, input [3:0] yy, input [6:0] d);
    begin
      x = xx; y = yy; di = d; p1_l = pg; p2_l = !pg;   // pg 0 = page 1
      #200 ld_l = 0; #400 ld_l = 1; #100 p1_l = 1; p2_l = 1;
      ref_mem[{pg, xy(xx, yy)}] = d; ref_ok[{pg, xy(xx, yy)}] = 1;
    end
  endtask

  integer nrd = 0, nfloat = 0;
  task rd (input pg, input [6:0] xx, input [3:0] yy, input c);
    reg [10:0] a;
    begin
      x = xx; y = yy; cur = c; p1_l = pg; p2_l = !pg;
      #700 t2h = 1; #100 t2h = 0; #200;
      a = {pg, xy(xx, yy)};
      if (ref_ok[a]) begin
        `CHECK(do_a === ref_mem[a], "async DO = written data")
        `CHECK(do_s === ref_mem[a], "sync DO = written data")
        if (do_a !== ref_mem[a] || do_s !== ref_mem[a])
          $display("    pg %0d x %o y %o: ref %o async %o sync %o", pg, xx, yy, ref_mem[a], do_a, do_s);
        nrd = nrd + 1;
      end
      `CHECK(bc_a === c && bc_s === c, "B CURSOR follows CURSOR")
      p1_l = 1; p2_l = 1;
    end
  endtask

  integer i, seed = 52;
  reg pg; reg [6:0] xx, d; reg [3:0] yy;
  initial begin
    for (i = 0; i < 2048; i = i + 1) ref_ok[i] = 0;
    // fill, then read back in random order, rewriting some cells on the way
    for (i = 0; i < 600; i = i + 1) begin
      pg = $random(seed); xx = $random(seed); yy = $random(seed); d = $random(seed);
      if (xx > 7'd79) xx = 7'd64 + xx[3:0];        // X runs 0..79 plus scratchpad
      wr(pg, xx, yy, d);
    end
    for (i = 0; i < 1500; i = i + 1) begin
      pg = $random(seed); xx = $random(seed); yy = $random(seed);
      if (xx > 7'd79) xx = 7'd64 + xx[3:0];
      if (i % 5 == 0) wr(pg, xx, yy, $random(seed));
      rd(pg, xx, yy, i[0]);
    end
    // no page selected: the buffer reads the floating bus as 1s
    x = 0; y = 0; p1_l = 1; p2_l = 1; #700 t2h = 1; #100 t2h = 0; #200;
    `CHECK(do_a === 7'h7F && do_s === 7'h7F, "no page selected reads 177")
    $display("  %0d reads checked against the reference map", nrd);
    `CHECK(nrd > 800, "enough reads")
    `DONE("tb_dp1")
  end
endmodule

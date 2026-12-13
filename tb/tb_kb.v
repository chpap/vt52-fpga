`timescale 1ns/1ps
// tb_kb -- keyboard sheet kb.v (async) and kb_sync.v side by side, driven by a
// PS/2 keyboard model (12.5 kHz clock, set 2 codes). For every PC key in
// kb_keys.vh (positions from MAME vt52.cpp): after its make code exactly that
// key address and 000 (the W4 end marker) read down on KEY UP H, on both
// models; after its break code only 000. Then: left/right Shift kept apart,
// Ctrl, Caps Lock latching, BREAK (F6) on LD LED FLAGS, E0 prefixes, the
// Pause sequence, AA (keyboard reset), and addresses 120-177 always up.
module tb_kb;
  `include "check.vh"
  `include "kb_keys.vh"
  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;

  reg  [7:0] ac = 8'o000;
  reg        ps2c = 1'b1, ps2d = 1'b1;
  tri1       PS2_CLK, PS2_DATA, brk_a, brk_s;
  assign PS2_CLK  = ps2c ? 1'bz : 1'b0;          // open collector, as on PS/2
  assign PS2_DATA = ps2d ? 1'bz : 1'b0;
  wire up_a, up_s;
  kb      A (.AC(ac), .KEY_UP_H(up_a), .LD_LED_FLAGS(brk_a), .CAPS_LOCK_L(), .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA));
  kb_sync S (.CLK(CLK), .AC(ac), .KEY_UP_H(up_s), .LD_LED_FLAGS(brk_s), .CAPS_LOCK_L(), .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA));

  // ---- PS/2 device: data changes while the clock is high, read on its fall
  task ps2_byte(input [7:0] b);
    integer i; reg [10:0] f;
    begin
      f = {1'b1, ~^b, b, 1'b0};
      for (i = 0; i < 11; i = i + 1) begin
        ps2d = f[i]; #20000; ps2c = 1'b0; #40000; ps2c = 1'b1; #20000;
      end
      ps2d = 1'b1; #200000;                          // gap between bytes
    end
  endtask
  task make(input e, input [7:0] c); begin if (e) ps2_byte(8'hE0); ps2_byte(c); end endtask
  task brk (input e, input [7:0] c); begin if (e) ps2_byte(8'hE0); ps2_byte(8'hF0); ps2_byte(c); end endtask

  // ---- scan all 128 addresses: which read down, on each model
  reg [127:0] dn_a, dn_s;
  task scan;
    integer i;
    begin
      for (i = 0; i < 128; i = i + 1) begin
        ac = i; #100;
        dn_a[i] = (up_a === 1'b0); dn_s[i] = (up_s === 1'b0);
      end
      ac = 0;
    end
  endtask
  function [127:0] bit_at(input [6:0] a); bit_at = 128'b1 << a; endfunction
  localparam [127:0] IDLE = 128'b1;                   // only 000

  integer k, nbad = 0;
  reg [15:0] t;
  initial begin
    #1000;
    scan;
    `CHECK(dn_a === IDLE && dn_s === IDLE, "idle: only 000 reads down")
    for (k = 0; k < NKEYS; k = k + 1) begin
      t = key_tab[k];
      make(t[15], t[14:7]); scan;
      if (dn_a !== (IDLE | bit_at(t[6:0])) || dn_s !== (IDLE | bit_at(t[6:0]))) begin
        nbad = nbad + 1;
        if (nbad <= 5) $display("    key %0d (%h%h): expected %o down, async %h sync %h", k, t[15], t[14:7], t[6:0], dn_a, dn_s);
      end
      brk(t[15], t[14:7]); scan;
      if (dn_a !== IDLE || dn_s !== IDLE) begin
        nbad = nbad + 1;
        if (nbad <= 5) $display("    key %0d (%h%h): still down after break", k, t[15], t[14:7]);
      end
    end
    $display("  %0d PC keys pressed and released, %0d wrong", NKEYS, nbad);
    `CHECK(nbad == 0, "every mapped key closes its VT52 switch")

    make(0, 8'h12); make(0, 8'h59); brk(0, 8'h12); scan;      // L+R shift, release L
    `CHECK(dn_a[7'o117] && dn_s[7'o117], "Shift held by the other Shift key")
    brk(0, 8'h59); scan;
    `CHECK(!dn_a[7'o117] && !dn_s[7'o117], "Shift released")
    make(0, 8'h14); make(1, 8'h14); brk(0, 8'h14); scan;      // L+R ctrl
    `CHECK(dn_a[7'o116] && dn_s[7'o116], "Ctrl held by the other Ctrl key")
    brk(1, 8'h14); scan;
    `CHECK(dn_a === IDLE && dn_s === IDLE, "Ctrl released")

    make(0, 8'h58); make(0, 8'h58); brk(0, 8'h58); scan;      // caps with a typematic repeat
    `CHECK(dn_a === (IDLE | bit_at(7'o114)) && dn_s === (IDLE | bit_at(7'o114)), "Caps Lock latches on")
    make(0, 8'h58); brk(0, 8'h58); scan;
    `CHECK(dn_a === IDLE && dn_s === IDLE, "Caps Lock unlatches")

    make(0, 8'h0B); scan;                                      // F6 = BREAK
    `CHECK(brk_a === 1'b0 && brk_s === 1'b0 && dn_a === IDLE && dn_s === IDLE, "BREAK pulls LD LED FLAGS low, outside the matrix")
    brk(0, 8'h0B);
    `CHECK(brk_a === 1'b1 && brk_s === 1'b1, "BREAK released")

    // Pause: E1 14 77 E1 F0 14 F0 77 must not press Ctrl or Num Lock
    ps2_byte(8'hE1); ps2_byte(8'h14); ps2_byte(8'h77); ps2_byte(8'hE1);
    ps2_byte(8'hF0); ps2_byte(8'h14); ps2_byte(8'hF0); ps2_byte(8'h77); scan;
    `CHECK(dn_a === IDLE && dn_s === IDLE, "Pause sequence ignored")

    make(0, 8'h1C); make(1, 8'h75); ps2_byte(8'hAA); scan;     // keys held, then AA
    `CHECK(dn_a === IDLE && dn_s === IDLE, "AA (keyboard reset) releases every key")

    make(0, 8'h1C); scan;                                      // 120..177 always up
    `CHECK(dn_a[127:7'o120] === 0 && dn_s[127:7'o120] === 0, "addresses 120-177 read up")
    brk(0, 8'h1C);

    `DONE("tb_kb")
  end
endmodule

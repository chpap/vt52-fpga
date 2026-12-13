// PS/2 byte -> VT52 "switch closed" table. Included inside kb.v and
// kb_sync.v; a Verilog port of the decode process of ps2_to_vt100.vhd
// (vt100-fpga), with the VT52 key map of ps2_vt52_map.vh.
//
// Scan code handling (set 2):
//   E0 xx       extended key (arrows, right Ctrl/Alt, keypad Enter, ...)
//   F0 xx       break (key released), also E0 F0 xx
//   E1 ...      Pause/Break: the 7 bytes after E1 are dropped
//   AA          keyboard self-test passed (power-up / hot plug): all keys up
//   typematic repeats of a held key just set the same bit again
// A key is down from its make code to its break code, so Shift, Ctrl and the
// REPEAT key work as the firmware expects (the VT52 has no auto-repeat of its
// own: holding REPEAT with a key repeats it).
`include "ps2_vt52_map.vh"

reg  [127:0] keys = 128'b0;
reg          ext = 1'b0, brk = 1'b0;
reg  [2:0]   skip = 3'd0;
// keys with two PC keys on one VT52 key, kept apart so that releasing one
// does not release the other
reg          lshift = 1'b0, rshift = 1'b0, lctrl = 1'b0, rctrl = 1'b0;
reg          caps_held = 1'b0;   // PC Caps Lock physically down
reg          caps_lock = 1'b0;   // VT52 CAPS LOCK latched (locking keycap)
reg          break_key = 1'b0;   // BREAK (F6), outside the matrix

task decode(input [7:0] code);
  reg [6:0] a; reg down;
  begin
    if (skip != 0)
      skip = skip - 1;
    else if (code == 8'hE0)
      ext = 1'b1;
    else if (code == 8'hF0)
      brk = 1'b1;
    else if (code == 8'hE1) begin
      skip = 3'd7;                       // Pause: E1 14 77 E1 F0 14 F0 77
      ext = 1'b0; brk = 1'b0;
    end else if (code == 8'hAA && !ext && !brk) begin
      keys = 128'b0;                     // keyboard (re)connected
      lshift = 1'b0; rshift = 1'b0; lctrl = 1'b0; rctrl = 1'b0;
      caps_held = 1'b0; break_key = 1'b0;
    end else begin
      down = ~brk;
      a = ps2_vt52(ext, code);
      if      (!ext && code == 8'h12) lshift = down;
      else if (!ext && code == 8'h59) rshift = down;
      else if (!ext && code == 8'h14) lctrl = down;
      else if ( ext && code == 8'h14) rctrl = down;
      else if (!ext && code == 8'h0B) break_key = down;       // F6 -> BREAK
      else if (a == K_CAPS) begin
        if (down && !caps_held) caps_lock = ~caps_lock;      // toggle on the press
        caps_held = down;
      end else if (a != K_NONE)
        keys[a] = down;
      ext = 1'b0; brk = 1'b0;
    end
  end
endtask

// switch closed, per key address (the matrix crosspoints). Shift, Ctrl and
// Caps Lock never reach keys[]: decode() routes them to their own regs.
wire [127:0] closed = keys | ({127'b0, lshift | rshift} << K_SHIFT)
                           | ({127'b0, lctrl | rctrl}   << K_CTRL)
                           | ({127'b0, caps_lock}       << K_CAPS);

// kb.v -- VT52 keyboard 5411170 ("KEYBOARD VT61/VT50H"), sheet 2 of 5
// (MP00035 page 24), VT52 variation (5411170-4): asynchronous model.
//
// Ports are the keyboard's FC1 connector pins, plus PS2_CLK / PS2_DATA for a
// PC keyboard that stands in for the 83 key switches:
//   FC1-1   CAPS LOCK L     (VT61 / VT50H line; on the VT52 the Caps Lock
//                           switch is read through the matrix at 114, so the
//                           pin is left open here)
//   FC1-3   KEY UP H        74150 E5 output (low = the addressed key is down)
//   FC1-5, 7..13  AC7, AC6..AC0  key address from the terminal
//   FC1-6   LD LED FLAGS    VT61 LED latch strobe; on the VT52 jumper W2
//                           puts BRK KEY L on this pin (the BREAK key, outside
//                           the matrix). Driven low while BREAK is down,
//                           otherwise released (pull-up on the RUT board).
//   FC1-2, 14 +5 V; FC1-4, 15, 16 GND
//
// Inside: the sheet's chips (kb_matrix.vh: E6 7442, ten 7430s, E5 74150) as
// drawn, with the switches closed by a PS/2 keyboard:
//   - receiver: like a shift register clocked by the keyboard's own clock,
//     the PS/2 frame (start, 8 data bits LSB first, odd parity, stop) is
//     shifted in on the falling edges of PS2_CLK. A gap of more than 100 us
//     between clock edges restarts the frame (simulation timer standing in
//     for the idle detection of ps2_keyboard.vhd). Bad frames are dropped.
//   - decoder: ps2_vt52_decode.vh, ported from ps2_to_vt100.vhd (vt100-fpga);
//     key map ps2_vt52_map.vh, key positions from MAME vt52.cpp.
// The keyboard only listens: PS2_CLK and PS2_DATA are never driven.
// Not modelled: the VT61 LED latches E3/E4 (74175, not fitted on the VT52).
//
// Jumpers (VT52 column of the table on sheet 2): W1 in = E5 strobe grounded,
// W4 in = position 000 always closed. W2, W3, W5..W10 set the Caps Lock /
// Break / Repeat wiring, which this model takes from MAME instead.
`timescale 1ns/1ps

module kb #(
  parameter W1 = 1,
  parameter W4 = 1,
  parameter GAP_NS = 100000            // PS/2 frame restart after this idle time
) (
  input  wire [7:0] AC,               // FC1-13..7, 5: AC0..AC7
  output wire       KEY_UP_H,         // FC1-3
  inout  wire       LD_LED_FLAGS,     // FC1-6 (BRK KEY L on the VT52)
  inout  wire       CAPS_LOCK_L,      // FC1-1
  inout  wire       PS2_CLK,
  inout  wire       PS2_DATA
);
  `include "ps2_vt52_decode.vh"

  // ---- PS/2 receiver, clocked by the keyboard
  reg [10:0] frame = 11'h7FF;
  reg  [3:0] nbit = 4'd0;
  realtime   t_last = 0;
  always @(negedge PS2_CLK) begin
    if ($realtime - t_last > GAP_NS) nbit = 0;
    t_last = $realtime;
    frame = {PS2_DATA, frame[10:1]};
    if (nbit == 10) begin
      nbit = 0;
      if (frame[0] == 1'b0 && frame[10] == 1'b1 && ^frame[9:1] == 1'b1)
        decode(frame[8:1]);
    end else
      nbit = nbit + 1;
  end

  `include "kb_matrix.vh"

  assign LD_LED_FLAGS = break_key ? 1'b0 : 1'bz;
  assign CAPS_LOCK_L  = 1'bz;
  assign PS2_CLK      = 1'bz;
  assign PS2_DATA     = 1'bz;
endmodule

// kb_sync.v -- VT52 keyboard 5411170 sheet 2, synchronous twin of
// rtl/boards/kb.v: same ports plus the common CLK. The matrix chips are the
// same (kb_matrix.vh, combinational); the PS/2 receiver runs on CLK, a port
// of ps2_keyboard.vhd as used in vt100-fpga:
//   - PS2_CLK and PS2_DATA through two synchronizer flip-flops and a
//     debouncer (stable for 2^DEBOUNCE_BITS CLK, about 5 us)
//   - a data bit is shifted in at each falling edge of the debounced clock
//   - once the clock has stayed high for CLK_HZ / 18000 CLK (about 55 us),
//     the 11-bit frame is checked (start 0, stop 1, odd parity) and, if good,
//     its byte goes to the decoder (ps2_vt52_decode.vh) once
`timescale 1ns/1ps

module kb_sync #(
  parameter W1 = 1,
  parameter W4 = 1,
  parameter CLK_HZ = 27_648_000,
  parameter DEBOUNCE_BITS = 7          // 2^7 / 27.648 MHz = 4.6 us
) (
  input  wire       CLK,
  input  wire [7:0] AC,
  output wire       KEY_UP_H,
  output wire       LD_LED_FLAGS,     // released = 1 (open-collector lines read 1 in rtl/sync)
  output wire       CAPS_LOCK_L,
  inout  wire       PS2_CLK,
  inout  wire       PS2_DATA
);
  `include "ps2_vt52_decode.vh"

  // ---- synchronizers and debouncers
  reg [1:0] sync_ffs = 2'b11;
  always @(posedge CLK) sync_ffs <= {PS2_DATA, PS2_CLK};

  reg [1:0] ck_ff = 2'b11, dt_ff = 2'b11;
  reg [DEBOUNCE_BITS:0] ck_cnt = 0, dt_cnt = 0;
  reg ps2_clk_int = 1'b1, ps2_data_int = 1'b1;
  always @(posedge CLK) begin
    ck_ff <= {ck_ff[0], sync_ffs[0]};
    if (ck_ff[0] ^ ck_ff[1]) ck_cnt <= 0;
    else if (!ck_cnt[DEBOUNCE_BITS]) ck_cnt <= ck_cnt + 1;
    else ps2_clk_int <= ck_ff[1];
    dt_ff <= {dt_ff[0], sync_ffs[1]};
    if (dt_ff[0] ^ dt_ff[1]) dt_cnt <= 0;
    else if (!dt_cnt[DEBOUNCE_BITS]) dt_cnt <= dt_cnt + 1;
    else ps2_data_int <= dt_ff[1];
  end

  // ---- shift register, idle detection, byte out
  localparam IDLE = CLK_HZ / 18000;
  reg        ps2_clk_d = 1'b1;
  reg [10:0] ps2_word = 11'b0;
  // Wide enough for IDLE up to 65535 (CLK_HZ up to 1.18 GHz); a fixed width
  // instead of $clog2, which XST in ISE 13.x does not accept.
  reg [15:0] count_idle = 0;
  reg        code_new = 1'b0, code_new_d = 1'b0;
  reg  [7:0] code = 8'h00;
  wire       frame_ok = ~ps2_word[0] & ps2_word[10] & (^ps2_word[9:1]);
  always @(posedge CLK) begin
    ps2_clk_d <= ps2_clk_int;
    if (ps2_clk_d && !ps2_clk_int) ps2_word <= {ps2_data_int, ps2_word[10:1]};
    if (!ps2_clk_int) count_idle <= 0;
    else if (count_idle != IDLE) count_idle <= count_idle + 1;
    if (count_idle == IDLE && frame_ok) begin code_new <= 1'b1; code <= ps2_word[8:1]; end
    else code_new <= 1'b0;
    // one decode per byte: on the rising edge of code_new
    code_new_d <= code_new;
    if (code_new && !code_new_d) decode(code);
  end

  `include "kb_matrix.vh"

  assign LD_LED_FLAGS = ~break_key;
  assign CAPS_LOCK_L  = 1'b1;
  // PS2_CLK / PS2_DATA are only read (no driver here: an internal 'z' would
  // hide the pins from synthesis); the board gives them pull-ups.
endmodule

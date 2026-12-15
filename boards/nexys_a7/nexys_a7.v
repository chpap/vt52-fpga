// nexys_a7 -- VT52 on the Digilent Nexys A7 (Artix-7 XC7A100T-1CSG324C).
//
// Built from vt52_sync, the synchronous version: the board's 100 MHz oscillator
// (CLK100MHZ, pin E3) feeds an MMCM whose 27.647 MHz output is the common clock
// CLK (2 x dot clock); vt52_sync halves it to stand in for the VT52's E1
// 13.824 MHz crystal oscillator.
//
// Keyboard: a PS/2 keyboard on the USB HID port (the board's PIC24 presents a USB keyboard as PS/2), read by the keyboard sheet
// (kb_sync inside vt52_sync).
//
// Serial line: the FTDI USB-UART on the PROG/UART micro-USB port (J6), TTL
// levels (idle high). REC DATA H is low on mark, so the receive line is
// inverted; TRANS DATA L is already high on mark. S1 = 3 (full duplex, transmit
// follows S2) and S2 = G (9600 baud).
//
// On-line / off-line: holding the centre button (BTNC) for LONG_PRESS_CYC
// clock cycles (1 s) toggles the terminal between on-line and off-line, through
// vt52_sync's OFF_LINE_L input (the same node S1 position 1 grounds). It starts
// on-line; LED0 is lit while on-line. Short presses do nothing.
//
// Every other vt52 input is tied to a fixed value.
//
// Video: the VGA connector, made by vga_doubler from the VT52's 15 kHz
// signals; and the raw VT52 monitor signals (video, H sync, V sync) on Pmod JA
// pins 1, 2, 3.
//
// Other vt52 outputs are left open.
//
// ROM image paths are relative to the directory yosys runs in (the repo root).

module nexys_a7 #(
  parameter LONG_PRESS_CYC = 27_647_000   // 1 s of the 27.647 MHz clock
) (
  input  wire CLK100MHZ,   // E3
  // VGA connector (4 bits per colour)
  output wire [3:0] VGA_R, VGA_G, VGA_B,
  output wire VGA_HS, VGA_VS,
  // VT52 monitor signals, 15.36 kHz, on Pmod JA pins 1, 2, 3
  output wire VT_VID, VT_HSYNC, VT_VSYNC,
  // PS/2 keyboard (F4, B2)
  inout  wire PS2_CLK, PS2_DATA,
  // USB-UART bridge (FTDI): C4 = FTDI TX -> FPGA, D4 = FPGA -> FTDI RX
  input  wire UART_TXD_IN,
  output wire UART_RXD_OUT,
  // On-line / off-line: centre button (N17, high when pressed), LED0 (H17) = on-line
  input  wire BTNC,
  output wire LED0
);

  // ---------------------------------------------------------------- clock
  wire clk, mmcm_locked;                // 27.647 MHz
  vt52_mmcm MMCM (.clk_in(CLK100MHZ), .clk_out(clk), .locked(mmcm_locked));

  // ---------------------------------------------------------------- on-line button
  // A press counts as long once BTNC has stayed high for LONG_PRESS_CYC cycles
  // (bounces restart the count); each long press toggles on_line once.
  reg  [1:0]  btn_s   = 2'b00;          // BTNC into the clock domain
  reg  [24:0] btn_cnt = 25'd0;
  reg         btn_long = 1'b0;          // this press already counted
  reg         on_line  = 1'b1;
  always @(posedge clk) begin
    btn_s <= {btn_s[0], BTNC};
    if (!btn_s[1]) begin
      btn_cnt  <= 25'd0;
      btn_long <= 1'b0;
    end else if (!btn_long) begin
      if (btn_cnt == LONG_PRESS_CYC - 1) begin
        btn_long <= 1'b1;
        on_line  <= ~on_line;
      end else
        btn_cnt <= btn_cnt + 25'd1;
    end
  end
  assign LED0 = on_line;

  // ---------------------------------------------------------------- VT52
  wire sync_l, h_fly_h, vert_h, vid_z_h;
  // No copier: CSF L and CCF L idle high.

  vt52_sync #(
    .S1(3),                             // full duplex, transmit rate follows S2
    .S2(7),                             // G = 9600 baud
    .S3(0),                             // 8n1  - 1: 7e1
    .ROM_E29("roms/23-124a9.hex"),
    .ROM_E26("roms/23-125a9.hex"),
    .ROM_E37("roms/23-126a9.hex"),
    .ROM_E21("roms/23-127a9.hex"),
    .ROM_CG("roms/23-002b4.hex")
  ) VT52 (
    .CLK(clk),
    // J3
    .DIS_OSC_L(1'b1),                   // oscillator enabled
    .EXT_H(1'b1),
    .R_INIT_H(1'b0),                    // no remote init
    // J1 / J6: timing and video
    .B_OSC_A(), .TE(), .TF(), .TW(), .TG(), .TH(), .TJ(), .T2H(),
    .EN_CYCLE_L(), .HORIZ_L(), .SYNC_L(sync_l), .H_FLY_H(h_fly_h), .VERT_H(vert_h), .TSC_L(),
    .AUTO_INC_X_H(), .VSR_LD_H(), .CURSOR_LD_H(), .HZ60_J(), .INIT_L(), .VID_Z_H(vid_z_h),
    // character generator dots (for test)
    .CD(),
    // jump conditions: no copier / printer flags
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'b1), .KEY_UP_H(1'b1),      // unused with KB = 1
    // printer port, bell
    .C_LD_L(), .CEN_L(), .GRAPHIC_L(), .BELL_L(),
    // internal buses and test points
    .AC(), .DI(), .DO(), .B(), .X(), .Y(), .X8(), .MODE1_L(), .FLAG_L(),
    .DP2_LD_RAM_L(), .DP3_CURSOR_H(), .DP1_B_CURSOR_H(),
    .UR(), .UT(), .EOC(), .KEY_CLICK_L(),
    .A(), .D(), .E(), .F(), .G(), .H(), .BB(), .BC(),
    // J4: serial line via the USB-UART (REC DATA H low = mark, TTL idle high)
    .REC_DATA_H(~UART_TXD_IN), .TRANS_DATA_L(UART_RXD_OUT),
    .OFF_LINE_L(on_line),               // long press on BTNC toggles
    // J5: keyboard (the keyboard sheet adds its BREAK key)
    .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
    // test points
    .PC(), .LD_PC_L(), .PC_CLK_L()
  );

  // ---------------------------------------------------------------- video out
  // The VT52's own monitor signals (15.36 kHz), as on the video board
  assign VT_VID   = vid_z_h;
  assign VT_HSYNC = sync_l;             // low = sync
  assign VT_VSYNC = vert_h;             // high = sync

  // VGA: line doubler to 30.72 kHz, white text on black
  wire vga_vid;
  vga_doubler DBL (
    .CLK(clk), .VID(vid_z_h), .SYNC_L(sync_l), .VERT_H(vert_h), .H_FLY_H(h_fly_h),
    .VGA_VID(vga_vid), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS)
  );
  assign VGA_R = {4{vga_vid}};
  assign VGA_G = {4{vga_vid}};
  assign VGA_B = {4{vga_vid}};
endmodule

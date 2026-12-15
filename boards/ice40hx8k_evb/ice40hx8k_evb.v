// ice40hx8k_evb -- VT52 on the Olimex iCE40HX8K-EVB (iCE40HX8K-CT256).
//
// Built from vt52_sync, the synchronous version: the board's 100 MHz oscillator
// (CR1, FPGA pin J3) feeds an iCE40 PLL whose 27.679 MHz output is the common
// clock CLK (2 x dot clock); vt52_sync halves it to stand in for the VT52's E1
// 13.824 MHz crystal oscillator (13.839 MHz here, +0.11 %).
//
// Keyboard: a PS/2 keyboard on the iCE40-IO add-on's PS/2 connector, read by the keyboard sheet
// (kb_sync inside vt52_sync). Every other vt52 input is tied to a fixed value
// (the idle level a real terminal sees with no line attached).
//
// Video: VGA through the Olimex iCE40-IO add-on (pins as in the iCE40-IO
// demos), made by vga_doubler from the VT52's 15 kHz signals; and the raw
// VT52 monitor signals (video, H sync, V sync) on GPIO header pins 5, 7, 9.
//
// Other vt52 outputs are left open.
//
// ROM image paths are relative to the directory yosys runs in (the repo root).

module ice40hx8k_evb (
  input  wire CLK,   // J3: 100 MHz
  // VGA through the Olimex iCE40-IO add-on board (3 bits per colour)
  output wire [2:0] VGA_R, VGA_G, VGA_B,
  output wire VGA_HS, VGA_VS,
  // VT52 monitor signals, 15.36 kHz (GPIO header pins 5, 7, 9)
  output wire VT_VID, VT_HSYNC, VT_VSYNC,
  // PS/2 keyboard (iCE40-IO: G1, J5)
  inout  wire PS2_CLK, PS2_DATA
);

  // ---------------------------------------------------------------- clock
  wire clk_pll, pll_locked;             // 27.679 MHz
  vt52_pll PLL (.clock_in(CLK), .clock_out(clk_pll), .locked(pll_locked));

  // ---------------------------------------------------------------- VT52
  wire sync_l, h_fly_h, vert_h, vid_z_h;
  // No copier: CSF L and CCF L idle high.

  vt52_sync #(
    .ROM_E29("roms/23-124a9.hex"),
    .ROM_E26("roms/23-125a9.hex"),
    .ROM_E37("roms/23-126a9.hex"),
    .ROM_E21("roms/23-127a9.hex"),
    .ROM_CG("roms/23-002b4.hex")
  ) VT52 (
    .CLK(clk_pll),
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
    // J4: serial line idle (marking = REC DATA H low)
    .REC_DATA_H(1'b0), .TRANS_DATA_L(), .OFF_LINE_L(1'b1),   // S1 = 1: off-line anyway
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
    .CLK(clk_pll), .VID(vid_z_h), .SYNC_L(sync_l), .VERT_H(vert_h), .H_FLY_H(h_fly_h),
    .VGA_VID(vga_vid), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS)
  );
  assign VGA_R = {3{vga_vid}};
  assign VGA_G = {3{vga_vid}};
  assign VGA_B = {3{vga_vid}};
endmodule

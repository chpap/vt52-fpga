// ice40hx8k_evb -- VT52 on the Olimex iCE40HX8K-EVB (iCE40HX8K-CT256).
//
// Built from vt52_sync, the synchronous version: the board's 100 MHz oscillator
// (CR1, FPGA pin J3) feeds an iCE40 PLL whose 27.679 MHz output is the common
// clock CLK (2 x dot clock); vt52_sync halves it to stand in for the VT52's E1
// 13.824 MHz crystal oscillator (13.839 MHz here, +0.11 %).
//
// For now every other vt52 input is tied to a fixed value (the idle level a
// real terminal would see with no DP board, keyboard or line attached), and
// every output is left open.
//
// ROM image paths are relative to the directory yosys runs in (the repo root).

module ice40hx8k_evb (
  input wire CLK          // J3: 100 MHz
);

  // ---------------------------------------------------------------- clock
  wire clk_pll, pll_locked;             // 27.679 MHz
  vt52_pll PLL (.clock_in(CLK), .clock_out(clk_pll), .locked(pll_locked));

  // ---------------------------------------------------------------- VT52
  vt52_sync #(
    .ROM_E29("roms/23-124a9.hex"),
    .ROM_E26("roms/23-125a9.hex"),
    .ROM_E37("roms/23-126a9.hex"),
    .ROM_E21("roms/23-127a9.hex")
  ) VT52 (
    .CLK(clk_pll),
    // J3
    .DIS_OSC_L(1'b1),                   // oscillator enabled
    .EXT_H(1'b1),
    .R_INIT_H(1'b0),                    // no remote init
    // J1 / J6: video inputs from the DP board
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .MODE1_L(1'b1),
    .B_OSC_A(), .TE(), .TF(), .TW(), .TG(), .TH(), .TJ(), .T2H(),
    .EN_CYCLE_L(), .HORIZ_L(), .SYNC_L(), .H_FLY_H(), .VERT_H(), .TSC_L(),
    .AUTO_INC_X_H(), .VSR_LD_H(), .CURSOR_LD_H(), .HZ60_J(), .INIT_L(),
    // J2: DP board
    // DP2/DP3 (not built yet): no RAM write, no page selected
    .DP2_LD_RAM_L(1'b1), .DP3_PAGE1_SEL_L(1'b1), .DP3_PAGE2_SEL_L(1'b1),
    .DP3_X(7'h00), .DP3_Y(4'h0), .DP3_CURSOR_H(1'b0), .DO(), .DP1_B_CURSOR_H(),
    .M2B(1'b0), .M2U(1'b0), .RUFL(1'b0),
    .MUX_A(1'b0), .MUX_B(1'b0),
    .AC(7'h7F),                         // DP board bus idle high
    .FLAG_L(1'b1),                      // no jumps
    .IROM(1'b1),
    .DI(), .B(), .UR(), .UT(), .EOC(), .KEY_CLICK_L(),
    .A(), .D(), .E(), .F(), .G(), .H(), .BB(), .BC(),
    // J4: serial line idle (marking)
    .REC_DATA_H(1'b1), .TRANS_DATA_L(),
    // J5: keyboard
    .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    // test points
    .PC(), .LD_PC_L(), .PC_CLK_L()
  );

endmodule

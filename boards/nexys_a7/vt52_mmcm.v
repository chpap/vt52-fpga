// vt52_mmcm -- Artix-7 MMCM: 100 MHz board oscillator -> 27.647 MHz, the
// vt52_sync common clock (2 x the 13.824 MHz dot clock).
// VCO = 100 MHz * 47 / 5 = 940 MHz (range 600..1200 MHz for speed grade -1),
// CLKOUT0 = 940 / 34 = 27.647 MHz, 34 ppm below 27.648 MHz (inside a
// crystal's tolerance). Integer dividers only; the exact value needs the
// fractional divider: DIVCLK 5, MULT 54.0, CLKOUT0_DIVIDE_F 39.0625.
module vt52_mmcm (
  input  wire clk_in,       // 100 MHz
  output wire clk_out,      // 27.647 MHz, on a BUFG
  output wire locked
);
  wire clkfb, clkfb_buf, clk0;

  MMCME2_BASE #(
    .CLKIN1_PERIOD(10.0),
    .DIVCLK_DIVIDE(5),
    .CLKFBOUT_MULT_F(47.0),
    .CLKOUT0_DIVIDE_F(34.0)
  ) mmcm (
    .CLKIN1(clk_in),
    .CLKFBIN(clkfb_buf),
    .CLKFBOUT(clkfb),
    .CLKOUT0(clk0),
    .LOCKED(locked),
    .RST(1'b0),
    .PWRDWN(1'b0)
  );

  BUFG fb_buf  (.I(clkfb), .O(clkfb_buf));
  BUFG out_buf (.I(clk0),  .O(clk_out));
endmodule

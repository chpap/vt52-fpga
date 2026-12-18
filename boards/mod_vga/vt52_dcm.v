// vt52_dcm -- Spartan-3A DCM_SP frequency synthesizer: 25 MHz board oscillator
// -> 27.632 MHz, the vt52_sync common clock (2 x the 13.824 MHz dot clock).
// CLKFX = 25 MHz * 21 / 19 = 27.632 MHz, 594 ppm (0.06 %) below 27.648 MHz:
// the closest a single DCM gets (M 2..32, D 1..32). Baud rates and the 60 Hz
// frame are 0.06 % slow, well inside what a UART and a monitor accept.
// CLKFX only, no CLK0 feedback (CLK_FEEDBACK "NONE").
module vt52_dcm (
  input  wire clk_in,       // 25 MHz, on a global clock pin (P83, GCLK4)
  output wire clk_out,      // 27.632 MHz, on a BUFG
  output wire locked
);
  wire clkin_buf, clkfx;

  IBUFG in_buf (.I(clk_in), .O(clkin_buf));

  DCM_SP #(
    .CLKIN_PERIOD(40.0),
    .CLKFX_MULTIPLY(21),
    .CLKFX_DIVIDE(19),
    .CLK_FEEDBACK("NONE"),
    .DFS_FREQUENCY_MODE("LOW"),
    .STARTUP_WAIT("FALSE")
  ) dcm (
    .CLKIN(clkin_buf),
    .CLKFB(1'b0),
    .RST(1'b0),
    .PSEN(1'b0), .PSINCDEC(1'b0), .PSCLK(1'b0),
    .DSSEN(1'b0),
    .CLKFX(clkfx),
    .CLK0(), .CLK90(), .CLK180(), .CLK270(), .CLK2X(), .CLK2X180(),
    .CLKDV(), .CLKFX180(), .PSDONE(), .STATUS(),
    .LOCKED(locked)
  );

  BUFG out_buf (.I(clkfx), .O(clk_out));
endmodule

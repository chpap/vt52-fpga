// vt52_pll -- iCE40 PLL: 100 MHz board oscillator -> 27.679 MHz.
// This is the vt52_sync common clock, 2 x the 13.824 MHz VT52 dot clock
// (+0.11 %, which moves H to 15.38 kHz, frame to 60.07 Hz, 9600 baud to 9611).
// Settings from: icepll -i 100 -o 27.648
module vt52_pll (
  input  wire clock_in,     // 100 MHz
  output wire clock_out,    // 27.679 MHz
  output wire locked
);
  SB_PLL40_CORE #(
    .FEEDBACK_PATH("SIMPLE"),
    .DIVR(4'b0110),         // DIVR =  6
    .DIVF(7'b0111101),      // DIVF = 61
    .DIVQ(3'b101),          // DIVQ =  5
    .FILTER_RANGE(3'b001)   // FILTER_RANGE = 1
  ) pll (
    .LOCK(locked),
    .RESETB(1'b1),
    .BYPASS(1'b0),
    .REFERENCECLK(clock_in),
    .PLLOUTCORE(clock_out)
  );
endmodule

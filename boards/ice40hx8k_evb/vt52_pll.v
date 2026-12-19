// vt52_pll -- two cascaded iCE40 PLLs: 100 MHz board oscillator -> 27.6476 MHz.
// This is the vt52_sync common clock, 2 x the 13.824 MHz VT52 dot clock.
//
// No single iCE40 PLL makes 27.648 MHz from 100 MHz: the ratio is
// 27.648 / 100 = 864 / 3125 = 2^5 * 3^3 / 5^5, and a PLL divides by at most
// 16 (DIVR + 1) times a power of two (DIVQ). The best single PLL is 27.679 MHz
// (+1106 ppm: 9600 baud comes out as 9611). Two PLLs in series give
// 100 * 26/48 * 49/96 = 27.647569 MHz, 15.6 ppm (0.0016 %) below 27.648 MHz,
// well inside the 100 MHz oscillator's own tolerance: 9600 baud is 9599.85,
// H 15.360 kHz, frame 60.00 Hz.
//
//   PLL A: 100 MHz / 3 = 33.33 MHz PFD, x26 = 866.7 MHz VCO, /16 = 54.1667 MHz
//          (icepll -i 100 -o 54.1667)
//   PLL B: 54.1667 MHz / 3 = 18.06 MHz PFD, x49 = 884.7 MHz VCO, /32 = 27.6476 MHz
//          (icepll -i 54.1666667 -o 27.648)
//
// The iCE40HX8K has two PLLs; this uses both. PLL B is held in reset until
// PLL A locks; locked is PLL B's lock.
module vt52_pll (
  input  wire clock_in,     // 100 MHz
  output wire clock_out,    // 27.6476 MHz
  output wire locked
);
  wire clk_a, lock_a;

  SB_PLL40_CORE #(
    .FEEDBACK_PATH("SIMPLE"),
    .DIVR(4'b0010),         // DIVR =  2
    .DIVF(7'b0011001),      // DIVF = 25
    .DIVQ(3'b100),          // DIVQ =  4
    .FILTER_RANGE(3'b011)   // FILTER_RANGE = 3
  ) pll_a (
    .LOCK(lock_a),
    .RESETB(1'b1),
    .BYPASS(1'b0),
    .REFERENCECLK(clock_in),
    .PLLOUTGLOBAL(clk_a)
  );

  SB_PLL40_CORE #(
    .FEEDBACK_PATH("SIMPLE"),
    .DIVR(4'b0010),         // DIVR =  2
    .DIVF(7'b0110000),      // DIVF = 48
    .DIVQ(3'b101),          // DIVQ =  5
    .FILTER_RANGE(3'b010)   // FILTER_RANGE = 2
  ) pll_b (
    .LOCK(locked),
    .RESETB(lock_a),
    .BYPASS(1'b0),
    .REFERENCECLK(clk_a),
    .PLLOUTGLOBAL(clock_out)
  );
endmodule

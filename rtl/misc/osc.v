`timescale 1ns/1ps
// Crystal oscillator module (RUT E1, 13.824 MHz). Free-running square wave.
// On RUT sheet 2 the module is drawn with pin 1 = GND, pin 2 = +5 V, pin 3 = output.
module osc #(parameter real FREQ_MHZ = 13.824) (
  output reg OUT = 1'b0
);
  localparam real HALF = 500.0 / FREQ_MHZ;   // ns
  always #(HALF) OUT = ~OUT;
endmodule

`timescale 1ns/1ps
// 7430: 8-input NAND
// Pinout (DIP-14): A1 B2 C3 D4 E5 F6 GND7 Y8 NC9 NC10 G11 H12 NC13 VCC14
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module sn7430 #(parameter TPD = 10) (
  input  wire A, B, C, D, E, F, G, H,
  output wire Y
);
  assign #TPD Y = ~(A & B & C & D & E & F & G & H);
endmodule

`timescale 1ns/1ps
// 74193: Synchronous 4-bit up/down binary counter with dual clocks.
// Counts up on the rising edge of UP while DOWN is high, down on the rising edge of
// DOWN while UP is high. LOAD low loads A..D asynchronously (transparent while low).
// CLR high clears asynchronously and overrides LOAD.
// CO_N goes low while UP is low and Q = 15; BO_N goes low while DOWN is low and Q = 0.
// Pinout: B 1, QB 2, QA 3, DOWN 4, UP 5, QC 6, QD 7, GND 8,
//         D 9, C 10, LOAD 11, CO 12, BO 13, CLR 14, A 15, VCC 16
// (74192 is the BCD version: set MODULUS = 10.)
module sn74193 #(parameter TPD = 24, parameter MODULUS = 16, parameter TGLITCH = 1) (
  input  wire UP, DOWN, LOAD_N, CLR,
  input  wire A, B, C, D,
  output wire QA, QB, QC, QD, CO_N, BO_N
);
  localparam [3:0] TOP = MODULUS - 1;
  // Async control inputs pass through an inertial filter: pulses shorter than TGLITCH
  // (e.g. zero-width hazards from 0-delay gates) are ignored, as real TTL would.
  wire #TGLITCH clr = CLR, load_n = LOAD_N;
  reg [3:0] q = 4'd0;
  wire async = (clr === 1'b1) || (load_n === 1'b0);
  always @(posedge UP)
    if (!async && DOWN === 1'b1) q <= (q == TOP) ? 4'd0 : q + 4'd1;
  always @(posedge DOWN)
    if (!async && UP === 1'b1)   q <= (q == 4'd0) ? TOP : q - 4'd1;
  always @(clr or load_n or A or B or C or D)
    if (clr)          q <= 4'd0;
    else if (!load_n) q <= {D, C, B, A};
  assign #TPD {QD, QC, QB, QA} = q;
  assign #TPD CO_N = ~(~UP   & (q == TOP));
  assign #TPD BO_N = ~(~DOWN & (q == 4'd0));
endmodule

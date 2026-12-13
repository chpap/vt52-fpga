`timescale 1ns/1ps
// AY-5-1013 / TR1402A / TMS6011 UART (40-pin). Behavioural, but timed only by its own
// pins: the transmitter runs on TCP edges, the receiver on RCP edges (both 16x the bit
// rate), and everything else is level-sensitive. There is no hidden system clock.
//
// Pinout: VCC 1, VGG 2, GND 3, RDE 4, RD8..RD1 5..12, PE 13, FE 14, OR 15, SWE 16,
//   RCP 17, RDAV 18, DAV 19, SI 20, XR 21, TBMT 22, DS 23, EOC 24, SO 25,
//   DB1..DB8 26..33, CS 34, NP 35, TSB 36, NB2 37, NB1 38, EPS 39, TCP 40
//
// Control (latched while CS is high): NB2:NB1 = 00 5 bits, 01 6, 10 7, 11 8 bits;
// NP = 1 no parity; EPS = 1 even parity; TSB = 1 two stop bits.
// Simplifications (not checked against the GI die):
//  * TX: DS low loads the holding register and drops TBMT; the start bit begins on the
//    next rising TCP once the shifter is idle. SO changes on rising TCP.
//  * RX: SI is sampled on falling RCP; a start bit is confirmed 8 clocks after the
//    falling edge, and every bit is then sampled at its centre (every 16 clocks).
//  * Received characters narrower than 8 bits have the unused RD bits set to 0.
module ay51013 #(parameter TPD = 50) (
  // control
  input  wire XR,                     // master reset, active high
  input  wire CS, NP, TSB, NB1, NB2, EPS,
  // transmitter
  input  wire TCP,
  input  wire [8:1] DB,
  input  wire DS_N,
  output wire SO, TBMT, EOC,
  // receiver
  input  wire RCP,
  input  wire SI,
  input  wire RDAV_N,                 // reset DAV, active low
  input  wire RDE_N,                  // received data output enable
  input  wire SWE_N,                  // status word output enable
  output wire [8:1] RD,
  output wire DAV, PE, FE, OR
);
  // ---------------- control register ----------------
  reg np = 1, tsb = 0, eps = 0; reg [1:0] nb = 2'b11;
  always @(CS or NP or TSB or NB1 or NB2 or EPS)
    if (CS) begin np = NP; tsb = TSB; eps = EPS; nb = {NB2, NB1}; end
  wire [3:0] nbits = 4'd5 + nb;

  // ---------------- transmitter ----------------
  reg [8:1] thr = 0; reg thr_full = 0;        // holding register
  reg [8:1] tsr = 0;                          // shift register
  reg [3:0] tdiv = 0;                         // 16x divider
  reg [3:0] tbit = 0;                         // bit index within the frame
  reg [1:0] tstate = 0;                       // 0 idle, 1 start, 2 data/parity, 3 stop
  reg       tpar = 0, so = 1, eoc = 1;
  reg       ds_seen = 0;                      // DS has gone low and back high

  always @(DS_N or XR)
    if (XR) begin thr_full = 0; ds_seen = 0; end
    else if (DS_N == 1'b0) begin thr = DB; thr_full = 1; ds_seen = 0; end
    else if (thr_full) ds_seen = 1;

  always @(posedge TCP or posedge XR)
    if (XR) begin
      tstate <= 0; so <= 1; eoc <= 1; tdiv <= 0;
    end else if (tstate == 0) begin
      if (thr_full && ds_seen) begin
        tsr <= thr; thr_full = 0; ds_seen = 0;
        tpar <= ^(thr & ((9'h100 >> (8 - nbits)) - 1)) ^ ~eps;   // odd parity unless EPS
        tstate <= 1; so <= 0; eoc <= 0; tdiv <= 0;
      end
    end else begin
      tdiv <= tdiv + 1;
      if (tdiv == 4'd15) begin
        case (tstate)
          1: begin tstate <= 2; tbit <= 1; so <= tsr[1]; end
          2: if (tbit < nbits)            begin tbit <= tbit + 1; so <= tsr[tbit + 1]; end
             else if (tbit == nbits && !np) begin tbit <= tbit + 1; so <= tpar; end
             else begin tstate <= 3; tbit <= 0; so <= 1; end
          3: if (tsb && tbit == 0) tbit <= 1;
             else begin tstate <= 0; eoc <= 1; end
        endcase
      end
    end
  // Parity bit is the XOR of the data bits, inverted for odd parity.
  assign #TPD SO   = so;
  assign #TPD EOC  = eoc;
  wire tbmt = ~thr_full;

  // ---------------- receiver ----------------
  reg [3:0] rdiv = 0; reg [3:0] rbit = 0; reg [1:0] rstate = 0;
  reg [8:1] rsr = 0, rhr = 0;
  reg dav = 0, pe = 0, fe = 0, ovr = 0, rpar = 0;

  always @(negedge RDAV_N) dav <= 0;
  always @(negedge RCP or posedge XR)
    if (XR) begin rstate <= 0; dav <= 0; pe <= 0; fe <= 0; ovr <= 0; rhr <= 0; end
    else case (rstate)
      0: if (SI == 1'b0) begin rstate <= 1; rdiv <= 1; end          // possible start bit
      1: begin
           rdiv <= rdiv + 1;
           if (rdiv == 4'd7) begin
             if (SI == 1'b0) begin rstate <= 2; rdiv <= 0; rbit <= 1; rsr <= 0; rpar <= 0; end
             else rstate <= 0;                                     // glitch, not a start bit
           end
         end
      2: begin
           rdiv <= rdiv + 1;
           if (rdiv == 4'd15) begin
             if (rbit <= nbits) begin rsr[rbit] <= SI; rpar <= rpar ^ SI; rbit <= rbit + 1; end
             else if (rbit == nbits + 1 && !np) begin rpar <= rpar ^ SI; rbit <= rbit + 1; end
             else begin                                             // stop bit centre
               rhr <= rsr; ovr <= dav; dav <= 1; fe <= ~SI;
               pe  <= np ? 1'b0 : (rpar ^ ~eps);
               rstate <= 3;
             end
           end
         end
      3: if (SI == 1'b1) rstate <= 0;                               // wait for line idle
    endcase

  assign #TPD RD  = RDE_N ? 8'bz : rhr;
  assign #TPD DAV = SWE_N ? 1'bz : dav;
  assign #TPD PE  = SWE_N ? 1'bz : pe;
  assign #TPD FE  = SWE_N ? 1'bz : fe;
  assign #TPD OR  = SWE_N ? 1'bz : ovr;
  assign #TPD TBMT= SWE_N ? 1'bz : tbmt;
endmodule

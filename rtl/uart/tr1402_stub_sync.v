// tr1402_stub_sync -- synthesizable twin of tr1402_stub: the tri-state outputs
// (RRD / SFD high) read as 1s, as on a pulled-up bus. Same pins, no CLK needed.
`timescale 1ns/1ps
// TR1402A UART (Western Digital; same pinout as TR1602A / AY-5-1013 / 6402),
// inactive black box. Port names are the TR1402A/TR1602A data sheet names.
//
// Nothing inside runs: every input is accepted and ignored, and every output
// sits at the idle level of a powered, reset, empty UART:
//   TRO = 1 (mark), THRE = 1, TRE = 1, DR = 0, PE = FE = OE = 0, RR = 0.
// RR8..RR1 float when RRD is high, and PE, FE, OE, DR, THRE float when SFD is
// high, as on the chip.
//
// Pin  Name   Function                             (ay51013.v name)
//  1   VCC    +5 V
//  2   VGG    -12 V
//  3   GND
//  4   RRD    receiver register disconnect          RDE_N
//  5-12 RR8..RR1 receiver holding register          RD[8:1]
// 13   PE     parity error                          PE
// 14   FE     framing error                         FE
// 15   OE     overrun error                         OR
// 16   SFD    status flags disconnect               SWE_N
// 17   RRC    receiver register clock (16x)         RCP
// 18   DRR    data received reset (active low)      RDAV_N
// 19   DR     data received                         DAV
// 20   RI     receiver input                        SI
// 21   MR     master reset                          XR
// 22   THRE   transmitter holding register empty    TBMT
// 23   THRL   transmitter holding register load (L) DS_N
// 24   TRE    transmitter register empty            EOC
// 25   TRO    transmitter register output           SO
// 26-33 TR1..TR8 transmitter holding register       DB[1:8]
// 34   CRL    control register load                 CS
// 35   PI     parity inhibit                        NP
// 36   SBS    stop bit select (1 = two)             TSB
// 37   WLS2   word length select 2                  NB2
// 38   WLS1   word length select 1                  NB1
// 39   EPE    even parity enable                    EPS
// 40   TRC    transmitter register clock (16x)      TCP
module tr1402_stub_sync #(parameter TPD = 50) (
  input  wire       MR,
  input  wire       CRL, PI, SBS, WLS1, WLS2, EPE,
  input  wire       TRC,
  input  wire [8:1] TR,
  input  wire       THRL,
  output wire       TRO, THRE, TRE,
  input  wire       RRC,
  input  wire       RI,
  input  wire       DRR,
  input  wire       RRD,
  input  wire       SFD,
  output wire [8:1] RR,
  output wire       DR, PE, FE, OE
);
  assign #TPD TRO  = 1'b1;
  assign #TPD TRE  = 1'b1;
  assign #TPD RR   = RRD ? 8'hFF : 8'h00;
  assign #TPD THRE = SFD ? 1'b1 : 1'b1;
  assign #TPD DR   = SFD ? 1'b1 : 1'b0;
  assign #TPD PE   = SFD ? 1'b1 : 1'b0;
  assign #TPD FE   = SFD ? 1'b1 : 1'b0;
  assign #TPD OE   = SFD ? 1'b1 : 1'b0;
endmodule

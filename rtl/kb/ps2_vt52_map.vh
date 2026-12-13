// PS/2 scan code set 2 -> VT52 key address (the octal AC value the
// firmware scans: AC6..AC3 = column, the 7430 gate; AC2..AC0 = row, the 7442
// output). Key positions are from MAME's vt52.cpp input ports (KEYn bit b ->
// address b*8 + n), which agree with the numbers on the keyboard drawing
// (5411170 sheet 2: Shift 117, Ctrl 116, Caps Lock 114, ...).
// Returns 7'o177 for codes that have no VT52 key. Included inside a module.
//
// PC key                 VT52 key
//   letters, digits, punctuation, Space, Tab, Esc, Enter (Return),
//   Backspace, Delete     same key
//   [ {                   [ ]      (VT52: [ unshifted, ] shifted)
//   ] }                   { }
//   Left/Right Shift      SHIFT    Left/Right Ctrl   CTRL
//   Caps Lock             CAPS LOCK (latching, handled by the caller)
//   F1, F2, F3            keypad blank keys left (blue), centre (red), right (grey)
//   Num Lock, KP /, KP *  the same three blank keys
//   F5, Print Screen      COPY     F6                BREAK (handled by the caller)
//   F7, Scroll Lock       SCROLL   F8, Insert, Right Alt   LINE FEED
//   F9, Left Alt          REPEAT
//   arrows                arrows   keypad 0-9 . Enter      keypad 0-9 . ENTER
localparam [6:0] K_NONE  = 7'o177;
localparam [6:0] K_SHIFT = 7'o117;
localparam [6:0] K_CTRL  = 7'o116;
localparam [6:0] K_CAPS  = 7'o114;

function [6:0] ps2_vt52(input ext, input [7:0] code);
  begin
    ps2_vt52 = K_NONE;
    if (!ext)
      case (code)
        // letters
        8'h1C: ps2_vt52 = 7'o046;  // A
        8'h32: ps2_vt52 = 7'o043;  // B
        8'h21: ps2_vt52 = 7'o050;  // C
        8'h23: ps2_vt52 = 7'o053;  // D
        8'h24: ps2_vt52 = 7'o073;  // E
        8'h2B: ps2_vt52 = 7'o023;  // F
        8'h34: ps2_vt52 = 7'o072;  // G
        8'h33: ps2_vt52 = 7'o042;  // H
        8'h43: ps2_vt52 = 7'o024;  // I
        8'h3B: ps2_vt52 = 7'o045;  // J
        8'h42: ps2_vt52 = 7'o074;  // K
        8'h4B: ps2_vt52 = 7'o011;  // L
        8'h3A: ps2_vt52 = 7'o035;  // M
        8'h31: ps2_vt52 = 7'o025;  // N
        8'h44: ps2_vt52 = 7'o031;  // O
        8'h4D: ps2_vt52 = 7'o051;  // P
        8'h15: ps2_vt52 = 7'o056;  // Q
        8'h2D: ps2_vt52 = 7'o052;  // R
        8'h1B: ps2_vt52 = 7'o040;  // S
        8'h2C: ps2_vt52 = 7'o022;  // T
        8'h3C: ps2_vt52 = 7'o034;  // U
        8'h2A: ps2_vt52 = 7'o033;  // V
        8'h1D: ps2_vt52 = 7'o030;  // W
        8'h22: ps2_vt52 = 7'o060;  // X
        8'h35: ps2_vt52 = 7'o055;  // Y
        8'h1A: ps2_vt52 = 7'o070;  // Z
        // digits
        8'h45: ps2_vt52 = 7'o071;  // 0
        8'h16: ps2_vt52 = 7'o076;  // 1
        8'h1E: ps2_vt52 = 7'o020;  // 2
        8'h26: ps2_vt52 = 7'o013;  // 3
        8'h25: ps2_vt52 = 7'o032;  // 4
        8'h2E: ps2_vt52 = 7'o012;  // 5
        8'h36: ps2_vt52 = 7'o054;  // 6
        8'h3D: ps2_vt52 = 7'o044;  // 7
        8'h3E: ps2_vt52 = 7'o014;  // 8
        8'h46: ps2_vt52 = 7'o041;  // 9
        // punctuation
        8'h0E: ps2_vt52 = 7'o064;  // ` ~
        8'h4E: ps2_vt52 = 7'o057;  // - _
        8'h55: ps2_vt52 = 7'o063;  // = +
        8'h54: ps2_vt52 = 7'o077;  // [ -> [ ]
        8'h5B: ps2_vt52 = 7'o027;  // ] -> { }
        8'h5D: ps2_vt52 = 7'o062;  // \ |
        8'h4C: ps2_vt52 = 7'o021;  // ; :
        8'h52: ps2_vt52 = 7'o047;  // ' "
        8'h41: ps2_vt52 = 7'o075;  // , <
        8'h49: ps2_vt52 = 7'o065;  // . >
        8'h4A: ps2_vt52 = 7'o037;  // / ?
        // control keys
        8'h29: ps2_vt52 = 7'o015;  // Space
        8'h0D: ps2_vt52 = 7'o026;  // Tab
        8'h76: ps2_vt52 = 7'o036;  // Esc
        8'h5A: ps2_vt52 = 7'o066;  // Enter -> RETURN
        8'h66: ps2_vt52 = 7'o003;  // Backspace -> BACK SPACE
        8'h58: ps2_vt52 = K_CAPS;  // Caps Lock
        8'h12: ps2_vt52 = K_SHIFT; // left Shift
        8'h59: ps2_vt52 = K_SHIFT; // right Shift
        8'h14: ps2_vt52 = K_CTRL;  // left Ctrl
        8'h11: ps2_vt52 = 7'o115;  // left Alt -> REPEAT
        // function keys
        8'h05: ps2_vt52 = 7'o113;  // F1 -> keypad blank (left, blue)
        8'h06: ps2_vt52 = 7'o004;  // F2 -> keypad blank (centre, red)
        8'h04: ps2_vt52 = 7'o103;  // F3 -> keypad blank (right, grey)
        8'h03: ps2_vt52 = 7'o067;  // F5 -> COPY
        8'h83: ps2_vt52 = 7'o016;  // F7 -> SCROLL
        8'h7E: ps2_vt52 = 7'o016;  // Scroll Lock -> SCROLL
        8'h0A: ps2_vt52 = 7'o061;  // F8 -> LINE FEED
        8'h01: ps2_vt52 = 7'o115;  // F9 -> REPEAT
        // keypad
        8'h77: ps2_vt52 = 7'o113;  // Num Lock -> blank (left)
        8'h7C: ps2_vt52 = 7'o103;  // KP * -> blank (right)
        8'h70: ps2_vt52 = 7'o110;  // KP 0
        8'h69: ps2_vt52 = 7'o005;  // KP 1
        8'h72: ps2_vt52 = 7'o010;  // KP 2
        8'h7A: ps2_vt52 = 7'o105;  // KP 3
        8'h6B: ps2_vt52 = 7'o006;  // KP 4
        8'h73: ps2_vt52 = 7'o007;  // KP 5
        8'h74: ps2_vt52 = 7'o106;  // KP 6
        8'h6C: ps2_vt52 = 7'o001;  // KP 7
        8'h75: ps2_vt52 = 7'o112;  // KP 8
        8'h7D: ps2_vt52 = 7'o101;  // KP 9
        8'h71: ps2_vt52 = 7'o017;  // KP .
        default: ps2_vt52 = K_NONE;
      endcase
    else
      case (code)
        8'h14: ps2_vt52 = K_CTRL;  // right Ctrl
        8'h11: ps2_vt52 = 7'o061;  // right Alt -> LINE FEED
        8'h70: ps2_vt52 = 7'o061;  // Insert -> LINE FEED
        8'h71: ps2_vt52 = 7'o002;  // Delete -> DELETE
        8'h75: ps2_vt52 = 7'o104;  // Up
        8'h72: ps2_vt52 = 7'o102;  // Down
        8'h6B: ps2_vt52 = 7'o107;  // Left
        8'h74: ps2_vt52 = 7'o100;  // Right
        8'h4A: ps2_vt52 = 7'o004;  // KP / -> blank (centre)
        8'h5A: ps2_vt52 = 7'o111;  // KP Enter -> ENTER
        8'h7C: ps2_vt52 = 7'o067;  // Print Screen -> COPY
        default: ps2_vt52 = K_NONE; // incl. fake shifts E0 12 / E0 59
      endcase
  end
endfunction

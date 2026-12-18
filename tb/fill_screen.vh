// FILL_SCREEN_TASK(name, top) declares a task that writes printable codes
// (041..176) straight into both 2102 pages of a vt52 instance;
// FILL_SCREEN_TASK_SYNC(name, top) does the same for a vt52_sync instance,
// whose chips sit in dp1_sync's "chips" generate block, or, with RAM_PACKED
// defined (vt52_sync BRAM = 1), in its packed 1K x 7 page memories. The
// firmware's scratchpad is left out: MAME address bits A9 A8 = 1 1 and
// A5 A4 = 1 1, which on the 2102 pins (DP1: ra = X0 X1 X2 X3 A5 A4 Y0 Y1 A1 A0)
// is ra[1:0] = ra[5:4] = 11.
`define FILL_SCREEN_CHIPS(top, i, c1, c2) \
        top.E52.mem[i] = c1[0]; top.E51.mem[i] = c1[1]; top.E50.mem[i] = c1[2]; \
        top.E49.mem[i] = c1[3]; top.E48.mem[i] = c1[4]; top.E47.mem[i] = c1[5]; \
        top.E46.mem[i] = c1[6]; \
        top.page2.E45.mem[i] = c2[0]; top.page2.E44.mem[i] = c2[1]; top.page2.E43.mem[i] = c2[2]; \
        top.page2.E42.mem[i] = c2[3]; top.page2.E41.mem[i] = c2[4]; top.page2.E40.mem[i] = c2[5]; \
        top.page2.E39.mem[i] = c2[6];
`define FILL_SCREEN_BODY(WRITE) \
    integer i; reg [6:0] c1, c2; \
    begin \
      for (i = 0; i < 1024; i = i + 1) if (!(i[1:0] == 2'b11 && i[5:4] == 2'b11)) begin \
        c1 = 7'o41 + (i % 94); \
        c2 = 7'o41 + ((i + 47) % 94); \
        WRITE \
      end \
    end
`define FILL_SCREEN_TASK(name, top) \
  task name; \
  `FILL_SCREEN_BODY(`FILL_SCREEN_CHIPS(top.DP1, i, c1, c2)) \
  endtask
`ifdef RAM_PACKED
`define FILL_SCREEN_TASK_SYNC(name, top) \
  task name; \
  `FILL_SCREEN_BODY(top.DP1.packed.mem_p1[i] = c1; top.DP1.packed.mem_p2[i] = c2;) \
  endtask
`else
`define FILL_SCREEN_TASK_SYNC(name, top) \
  task name; \
  `FILL_SCREEN_BODY(`FILL_SCREEN_CHIPS(top.DP1.chips, i, c1, c2)) \
  endtask
`endif

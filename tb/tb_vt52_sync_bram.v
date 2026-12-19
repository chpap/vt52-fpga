// tb_vt52_sync_bram -- tb_vt52_sync with vt52_sync's BRAM = 1 (the small-FPGA
// build: microcode and character ROMs read through a register, 2102s packed
// per page), against the same asynchronous reference.
`define ALT
`define CSF_INIT 1'b0
`define KEY_INIT 1'b1
`define TB_NAME "tb_vt52_sync_bram"
`define BRAM_TB 1
`define RAM_PACKED
`include "tb_vt52_sync.v"

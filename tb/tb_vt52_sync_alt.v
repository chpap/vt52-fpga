// tb_vt52_sync_alt -- tb_vt52_sync with the jump condition inputs at their
// other level (CSF L, CCF L high; KEY UP H low: a key held down).
`define ALT
`define CSF_INIT 1'b1
`define KEY_INIT 1'b0
`define TB_NAME "tb_vt52_sync_alt"
`include "tb_vt52_sync.v"

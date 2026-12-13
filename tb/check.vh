// Shared self-check helpers for the testbenches.
integer errors = 0;
`define CHECK(cond, msg) \
  if (!(cond)) begin errors = errors + 1; $display("FAIL %0t: %s", $time, msg); end
`define DONE(name) \
  begin if (errors == 0) $display("PASS %s", name); \
        else $display("FAIL %s: %0d errors", name, errors); $finish; end

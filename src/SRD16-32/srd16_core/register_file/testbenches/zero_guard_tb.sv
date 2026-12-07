`timescale 1ns/1ps
 
module zero_guard_tb;
 
  logic [3:0]  raddr1, raddr2, waddr;
  logic        we_in;
  logic [31:0] array_rdata1, array_rdata2;
  logic [31:0] rdata1, rdata2;
  logic        we_out;
 
  integer errors = 0, tests = 0;
 
  zero_guard dut (
    .raddr1(raddr1), .raddr2(raddr2), .waddr(waddr), .we_in(we_in),
    .array_rdata1(array_rdata1), .array_rdata2(array_rdata2),
    .rdata1(rdata1), .rdata2(rdata2), .we_out(we_out)
  );
 
  task automatic check(input string tag,
                       input logic [31:0] e1, e2, input logic ewe);
    #1;
    tests++;
    if (rdata1 !== e1 || rdata2 !== e2 || we_out !== ewe) begin
      errors++;
      $display("FAIL %s", tag);
      $display("rdata1 got=%h exp=%h", rdata1, e1);
      $display("rdata2 got=%h exp=%h", rdata2, e2);
      $display("we_out got=%b exp=%b", we_out, ewe);
    end
  endtask
 
  integer i;
  logic [31:0] pat1, pat2;
 
  initial begin
    array_rdata1 = 32'hAAAA_1111;
    array_rdata2 = 32'hBBBB_2222;
 
    $display("read port gating");
    raddr1 = 4'd0; raddr2 = 4'd0; waddr = 4'd1; we_in = 1'b0;
    check("both read r0", 32'b0, 32'b0, 1'b0);
 
    raddr1 = 4'd1; raddr2 = 4'd2;
    check("both read nonzero", array_rdata1, array_rdata2, 1'b0);
 
    raddr1 = 4'd0; raddr2 = 4'd5;
    check("p1=r0 p2=r5", 32'b0, array_rdata2, 1'b0);
 
    raddr1 = 4'd9; raddr2 = 4'd0;
    check("p1=r9 p2=r0", array_rdata1, 32'b0, 1'b0);
 
    $display("write enable gating");
    raddr1 = 4'd1; raddr2 = 4'd1;
 
    waddr = 4'd0; we_in = 1'b1;
    check("write r0, we_in=1 -> blocked", array_rdata1, array_rdata2, 1'b0);
 
    waddr = 4'd0; we_in = 1'b0;
    check("write r0, we_in=0 -> blocked", array_rdata1, array_rdata2, 1'b0);
 
    waddr = 4'd7; we_in = 1'b1;      // write to r7
    check("write r7, we_in=1 -> pass", array_rdata1, array_rdata2, 1'b1);
 
    waddr = 4'd7; we_in = 1'b0;      // we_in low must stay low
    check("write r7, we_in=0 -> low", array_rdata1, array_rdata2, 1'b0);
 
    // ---- exhaustive sweep over all addresses ----
    $display("exhaustive address sweep");
    we_in = 1'b1;
    for (i = 0; i < 16; i++) begin
      pat1 = 32'h1000_0000 + i;
      pat2 = 32'h2000_0000 + i;
      array_rdata1 = pat1;
      array_rdata2 = pat2;
      raddr1 = i[3:0];
      raddr2 = i[3:0];
      waddr  = i[3:0];
      #1;
      tests++;
      if (i == 0) begin
        if (rdata1 !== 32'b0 || rdata2 !== 32'b0 || we_out !== 1'b0) begin
          errors++;
          $display("FAIL sweep r0  rdata1=%h rdata2=%h we_out=%b (all must be 0)",
                   rdata1, rdata2, we_out);
        end
      end else begin
        if (rdata1 !== pat1 || rdata2 !== pat2 || we_out !== 1'b1) begin
          errors++;
          $display("FAIL sweep r%0d  rdata1=%h(exp %h) rdata2=%h(exp %h) we_out=%b(exp 1)",
                   i, rdata1, pat1, rdata2, pat2, we_out);
        end
      end
    end
 
    $display("\n ero_guard_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASSED");
    else             $display("%0d FAILURES", errors);
    $finish;
  end
 
endmodule
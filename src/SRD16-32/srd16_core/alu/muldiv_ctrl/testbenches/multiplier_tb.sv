`timescale 1ns/1ps
 
module multiplier_tb;
 
  logic        clk, rst_n;
  logic [31:0] a, b;
  logic        sign_a, sign_b, start;
  logic [63:0] product;
  logic        done;
 
  integer errors = 0;
  integer tests  = 0;
 
  multiplier dut (
    .clk(clk), .rst_n(rst_n),
    .a(a), .b(b),
    .sign_a(sign_a), .sign_b(sign_b), .start(start),
    .product(product), .done(done)
  );
 
  initial clk = 1'b0;
  always #5 clk = ~clk;
 
  function automatic logic [63:0] mul_expected
      (input logic [31:0] xa, xb, input logic sa, sb);
    longint          va, vb;
    longint unsigned res;
    va  = sa ? longint'($signed(xa)) : longint'(xa);
    vb  = sb ? longint'($signed(xb)) : longint'(xb);
    res = va * vb;
    return res[63:0];
  endfunction
 
  task automatic run_mul
      (input logic [31:0] ta, tb, input logic tsa, tsb, input bit verbose);
    logic [63:0] exp;
    integer      wd;
    @(negedge clk);
    a = ta; b = tb; sign_a = tsa; sign_b = tsb; start = 1'b1;
    @(negedge clk);
    start = 1'b0;
    wd = 0;
    while (!done) begin
      @(negedge clk);
      wd++;
      if (wd > 200) begin
        $display("[%0t] TIMEOUT: done never asserted (a=%h b=%h)", $time, ta, tb);
        errors++; return;
      end
    end
    exp = mul_expected(ta, tb, tsa, tsb);
    tests++;
    if (product === exp) begin
      if (verbose)
        $display("PASS  sa=%b sb=%b  a=%h b=%h -> %h", tsa, tsb, ta, tb, product);
    end else begin
      errors++;
      $display("FAIL  sa=%b sb=%b  a=%h b=%h", tsa, tsb, ta, tb);
      $display("        got %h", product);
      $display("        exp %h", exp);
    end
  endtask
 
  integer i;
  initial begin
    a = 0; b = 0; sign_a = 0; sign_b = 0; start = 0;
 
    // reset
    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
 
    $display("---- directed: unsigned x unsigned (00) ----");
    run_mul(32'd0,        32'd0,        0,0, 1);
    run_mul(32'd3,        32'd5,        0,0, 1);
    run_mul(32'd12345,    32'd6789,     0,0, 1);
    run_mul(32'h0001_0000,32'h0001_0000,0,0, 1);   // 2^16 * 2^16 = 2^32
    run_mul(32'hFFFF_FFFF,32'hFFFF_FFFF,0,0, 1);   // max * max
 
    $display("---- directed: signed x signed (11) ----");
    run_mul(-32'sd3,      32'sd5,       1,1, 1);    // -15
    run_mul(-32'sd3,     -32'sd5,       1,1, 1);    // +15
    run_mul( 32'sd1000,  -32'sd1000,    1,1, 1);    // -1,000,000
    run_mul(32'hFFFF_FFFF,32'hFFFF_FFFF,1,1, 1);    // -1 * -1 = 1
    run_mul(32'h8000_0000,32'h8000_0000,1,1, 1);    // (-2^31)^2 = 2^62
 
    $display("---- directed: signed x unsigned (10, MULHSU) ----");
    run_mul(32'hFFFF_FFFF,32'hFFFF_FFFF,1,0, 1);    // -1 * (2^32-1)
    run_mul(32'h8000_0000,32'd2,        1,0, 1);    // -2^31 * 2
    run_mul(-32'sd7,      32'd3,        1,0, 1);
 
    $display("---- randomized (2000 vectors, all modes) ----");
    for (i = 0; i < 2000; i++)
      run_mul($urandom, $urandom, $urandom_range(0,1), $urandom_range(0,1), 0);
 
    $display("\n==== multiplier_tb: %0d tests, %0d failures ====", tests, errors);
    if (errors == 0) $display("**** ALL TESTS PASSED ****");
    else             $display("**** %0d FAILURES ****", errors);
    $stop;
  end
 
  initial begin
    #2_000_000;
    $display("[%0t] GLOBAL TIMEOUT - simulation did not finish", $time);
    $stop;
  end
 
endmodule
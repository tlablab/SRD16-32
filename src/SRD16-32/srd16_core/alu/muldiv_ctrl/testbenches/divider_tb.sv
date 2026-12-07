`timescale 1ns/1ps
 
module divider_tb;
 
    logic        clk, rst_n;
    logic [31:0] a, b;
    logic        is_signed, start;
    logic [31:0] quotient, remainder;
    logic        done;

    integer errors = 0;
    integer tests  = 0;

    divider dut (
    .clk(clk), .rst_n(rst_n),
    .a(a), .b(b),
    .is_signed(is_signed), .start(start),
    .quotient(quotient), .remainder(remainder), .done(done)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic div_expected
      (input  logic [31:0] xa, xb, input logic sgn,
       output logic [31:0] q,  output logic [31:0] r);
    if (xb == 32'd0) begin
      q = 32'hFFFF_FFFF;                 // DIV / DIVU by zero
      r = xa;                            // REM / REMU by zero -> dividend
    end else if (sgn && xa == 32'h8000_0000 && xb == 32'hFFFF_FFFF) begin
      q = 32'h8000_0000;                 // signed overflow -> -2^31
      r = 32'h0000_0000;
    end else if (sgn) begin
      q = $signed(xa) / $signed(xb);     // truncates toward zero
      r = $signed(xa) % $signed(xb);     // sign of dividend
    end else begin
      q = xa / xb;                       // unsigned
      r = xa % xb;
    end
    endtask

    task automatic run_div
      (input logic [31:0] ta, tb, input logic tsgn, input bit verbose);
    logic [31:0] eq, er;
    integer      wd;
    @(negedge clk);
    a = ta; b = tb; is_signed = tsgn; start = 1'b1;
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
    div_expected(ta, tb, tsgn, eq, er);
    tests++;
    if (quotient === eq && remainder === er) begin
      if (verbose)
        $display("PASS  s=%b  a=%h b=%h -> q=%h r=%h", tsgn, ta, tb, quotient, remainder);
    end else begin
      errors++;
      $display("FAIL  s=%b  a=%h b=%h", tsgn, ta, tb);
      $display("        got q=%h r=%h", quotient, remainder);
      $display("        exp q=%h r=%h", eq, er);
    end
    endtask

    // ---- stimulus ----
    integer i;
    logic [31:0] ra, rb;
    initial begin
    a = 0; b = 0; is_signed = 0; start = 0;

    // reset
    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);

    $display("---- directed: unsigned normal ----");
    run_div(32'd9213,     32'd4,    0, 1);   // 2303 r 1
    run_div(32'd100,      32'd10,   0, 1);   // 10 r 0
    run_div(32'd7,        32'd3,    0, 1);   // 2 r 1
    run_div(32'd1,        32'd2,    0, 1);   // 0 r 1
    run_div(32'hFFFF_FFFF,32'd2,    0, 1);   // 7FFFFFFF r 1

    $display("---- directed: signed normal (trunc toward zero, rem=sign of dividend) ----");
    run_div(-32'sd7,      32'sd3,   1, 1);   // -2 r -1
    run_div( 32'sd7,     -32'sd3,   1, 1);   // -2 r  1
    run_div(-32'sd7,     -32'sd3,   1, 1);   //  2 r -1
    run_div(-32'sd100,    32'sd10,  1, 1);   // -10 r 0

    $display("---- directed: divide by zero ----");
    run_div(32'd5,        32'd0,    0, 1);   // q=FFFFFFFF r=00000005
    run_div( 32'sd5,      32'd0,    1, 1);   // q=FFFFFFFF r=00000005
    run_div(-32'sd5,      32'd0,    1, 1);   // q=FFFFFFFF r=FFFFFFFB (-5)

    $display("---- directed: signed overflow ----");
    run_div(32'h8000_0000,32'hFFFF_FFFF, 1, 1); // q=80000000 r=0

    $display("---- directed: by 1 and by self ----");
    run_div(32'd12345,    32'd1,     0, 1);
    run_div(32'd12345,    32'd12345, 0, 1);

    $display("---- randomized (1000 vectors, signed + unsigned) ----");
    for (i = 0; i < 1000; i++) begin
      ra = $urandom;
      rb = $urandom;                          // ~1 in 4e9 is zero; div0 path
      run_div(ra, rb, $urandom_range(0,1), 0);
    end

    $display("\n==== divider_tb: %0d tests, %0d failures ====", tests, errors);
    if (errors == 0) $display("**** ALL TESTS PASSED ****");
    else             $display("**** %0d FAILURES ****", errors);
    $finish;
    end

    // ---- global safety net ----
    initial begin
    #2_000_000;
    $display("[%0t] GLOBAL TIMEOUT - simulation did not finish", $time);
    $finish;
    end

endmodule
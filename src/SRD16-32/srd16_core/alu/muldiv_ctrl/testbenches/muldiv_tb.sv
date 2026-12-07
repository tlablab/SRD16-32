`timescale 1ns/1ps
 
module muldiv_tb;
 
  logic        clk, rst_n;
  logic [31:0] a, b;
  logic [4:0]  alu_op;
  logic        start;
 
  logic        mul_start, div_start;
  logic        sign_a, sign_b, div_signed;
  logic        mul_done, div_done;
  logic [63:0] product;
  logic [31:0] quotient, remainder;
 
  logic        busy;
  logic [31:0] result;
 
  integer errors = 0;
  integer tests  = 0;
 
  localparam logic [4:0] OP_MUL    = 5'b10000;
  localparam logic [4:0] OP_MULH   = 5'b10001;
  localparam logic [4:0] OP_MULHSU = 5'b10010;
  localparam logic [4:0] OP_MULHU  = 5'b10011;
  localparam logic [4:0] OP_DIV    = 5'b10100;
  localparam logic [4:0] OP_DIVU   = 5'b10101;
  localparam logic [4:0] OP_REM    = 5'b10110;
  localparam logic [4:0] OP_REMU   = 5'b10111;
 
  multiplier u_mul (
    .clk(clk), .rst_n(rst_n),
    .a(a), .b(b),
    .sign_a(sign_a), .sign_b(sign_b), .start(mul_start),
    .product(product), .done(mul_done)
  );
 
  divider u_div (
    .clk(clk), .rst_n(rst_n),
    .a(a), .b(b),
    .is_signed(div_signed), .start(div_start),
    .quotient(quotient), .remainder(remainder), .done(div_done)
  );
 
  muldiv_ctrl u_ctl (
    .clk(clk), .rst_n(rst_n),
    .alu_op(alu_op), .start(start),
    .mul_done(mul_done), .div_done(div_done),
    .product(product), .quotient(quotient), .remainder(remainder),
    .mul_start(mul_start), .div_start(div_start),
    .sign_a(sign_a), .sign_b(sign_b), .div_signed(div_signed),
    .busy(busy), .result(result)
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
 
  function automatic void div_expected
      (input logic [31:0] xa, xb, input logic sgn,
       output logic [31:0] q, output logic [31:0] r);
    if (xb == 32'd0) begin
      q = 32'hFFFF_FFFF;                 // DIV / DIVU by zero
      r = xa;                            // REM / REMU by zero -> dividend
    end else if (sgn && xa == 32'h8000_0000 && xb == 32'hFFFF_FFFF) begin
      q = 32'h8000_0000;                 // signed overflow
      r = 32'h0000_0000;
    end else if (sgn) begin
      q = $signed(xa) / $signed(xb);
      r = $signed(xa) % $signed(xb);
    end else begin
      q = xa / xb;
      r = xa % xb;
    end
  endfunction
 
  function automatic logic [31:0] expect_result
      (input logic [4:0] op, input logic [31:0] xa, xb);
    logic [63:0] p;
    logic [31:0] q, r;
    case (op)
      OP_MUL   : begin p = mul_expected(xa, xb, 1'b0, 1'b0); return p[31:0];  end
      OP_MULH  : begin p = mul_expected(xa, xb, 1'b1, 1'b1); return p[63:32]; end
      OP_MULHSU: begin p = mul_expected(xa, xb, 1'b1, 1'b0); return p[63:32]; end
      OP_MULHU : begin p = mul_expected(xa, xb, 1'b0, 1'b0); return p[63:32]; end
      OP_DIV   : begin div_expected(xa, xb, 1'b1, q, r); return q; end
      OP_DIVU  : begin div_expected(xa, xb, 1'b0, q, r); return q; end
      OP_REM   : begin div_expected(xa, xb, 1'b1, q, r); return r; end
      OP_REMU  : begin div_expected(xa, xb, 1'b0, q, r); return r; end
      default  : return 32'b0;
    endcase
  endfunction
 
  function automatic string op_name(input logic [4:0] op);
    case (op)
      OP_MUL   : return "MUL   ";  OP_MULH  : return "MULH  ";
      OP_MULHSU: return "MULHSU";  OP_MULHU : return "MULHU ";
      OP_DIV   : return "DIV   ";  OP_DIVU  : return "DIVU  ";
      OP_REM   : return "REM   ";  OP_REMU  : return "REMU  ";
      default  : return "OTHER ";
    endcase
  endfunction
 
  logic mul_start_d, div_start_d;
  always @(negedge clk) begin
    if (rst_n) begin
      if (mul_start && div_start) begin
        $display("FAIL [%0t] mul_start and div_start asserted together", $time);
        errors++;
      end
      if (mul_start && mul_start_d) begin
        $display("FAIL [%0t] mul_start held high for more than one cycle", $time);
        errors++;
      end
      if (div_start && div_start_d) begin
        $display("FAIL [%0t] div_start held high for more than one cycle", $time);
        errors++;
      end
    end
    mul_start_d <= mul_start;
    div_start_d <= div_start;
  end
 
  task automatic run_op (input logic [4:0] op, input logic [31:0] ta, tb,
                         input int gap, input bit verbose);
    logic [31:0] exp;
    integer      wd;
 
    repeat (gap) @(negedge clk);
 
    a = ta; b = tb; alu_op = op; start = 1'b1;
 
    #1;
    if (!busy) begin
      $display("FAIL [%0t] %s busy did not rise in the start cycle (a=%h b=%h)",
               $time, op_name(op), ta, tb);
      errors++;
    end
 
    @(negedge clk);
    start = 1'b0;
 
    wd = 0;
    while (busy) begin
      @(negedge clk);
      wd++;
      if (wd > 200) begin
        $display("FAIL [%0t] %s TIMEOUT: busy never fell (a=%h b=%h)",
                 $time, op_name(op), ta, tb);
        errors++;
        start = 1'b0;
        return;
      end
    end
 
    exp = expect_result(op, ta, tb);
    tests++;
    if (result === exp) begin
      if (verbose)
        $display("PASS  %s a=%h b=%h -> %h  (%0d cycles)",
                 op_name(op), ta, tb, result, wd);
    end else begin
      errors++;
      $display("FAIL  %s a=%h b=%h", op_name(op), ta, tb);
      $display("        got %h", result);
      $display("        exp %h", exp);
    end
  endtask
 
  task automatic run_non_muldiv (input logic [4:0] op);
    @(negedge clk);
    a = 32'd12; b = 32'd5; alu_op = op; start = 1'b1;
    #1;
    tests++;
    if (busy) begin
      $display("FAIL [%0t] busy asserted for non-mul/div opcode %b", $time, op);
      errors++;
    end
    @(negedge clk);
    if (mul_start || div_start) begin
      $display("FAIL [%0t] start pulse emitted for non-mul/div opcode %b", $time, op);
      errors++;
    end
    start = 1'b0;
    @(negedge clk);
  endtask
 
  integer i;
  logic [4:0] rop;
  initial begin
    a = 0; b = 0; alu_op = OP_MUL; start = 0;
    mul_start_d = 0; div_start_d = 0;
 
    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
 
    $display(" directed: one per opcode (checks the result mux) ");
    run_op(OP_MUL,    32'd3,          32'd5,          1, 1);  // 15
    run_op(OP_MULH,   32'hFFFF_FFFF,  32'hFFFF_FFFF,  1, 1);  // -1*-1 hi = 0
    run_op(OP_MULHSU, 32'hFFFF_FFFF,  32'hFFFF_FFFF,  1, 1);  // -1 * 4294967295
    run_op(OP_MULHU,  32'hFFFF_FFFF,  32'hFFFF_FFFF,  1, 1);  // hi = FFFFFFFE
    run_op(OP_DIV,   -32'sd7,         32'sd2,         1, 1);  // -3
    run_op(OP_DIVU,   32'd7,          32'd2,          1, 1);  // 3
    run_op(OP_REM,   -32'sd7,         32'sd2,         1, 1);  // -1
    run_op(OP_REMU,   32'd7,          32'd2,          1, 1);  // 1
 
    $display(" directed: quotient vs remainder on identical operands ");
    run_op(OP_DIV,    32'd9213,       32'd4,          1, 1);  // 2303
    run_op(OP_REM,    32'd9213,       32'd4,          1, 1);  // 1
 
    $display(" directed: low vs high product on identical operands ");
    run_op(OP_MUL,    32'h0001_0000,  32'h0001_0000,  1, 1);  // lo = 0
    run_op(OP_MULHU,  32'h0001_0000,  32'h0001_0000,  1, 1);  // hi = 1
 
    $display(" directed: divide edge cases ");
    run_op(OP_DIV,    32'd5,          32'd0,          1, 1);  // FFFFFFFF
    run_op(OP_REM,    32'd5,          32'd0,          1, 1);  // 5
    run_op(OP_DIVU,   32'd5,          32'd0,          1, 1);  // FFFFFFFF
    run_op(OP_REMU,   32'd5,          32'd0,          1, 1);  // 5
    run_op(OP_DIV,    32'h8000_0000,  32'hFFFF_FFFF,  1, 1);  // 80000000
    run_op(OP_REM,    32'h8000_0000,  32'hFFFF_FFFF,  1, 1);  // 0
 
    $display(" guard: base ALU opcodes must not start the unit ");
    run_non_muldiv(5'b00000);   // ADD
    run_non_muldiv(5'b00001);   // SUB
    run_non_muldiv(5'b00101);   // SLL  (bit 2 set, bit 4 clear)
    run_non_muldiv(5'b01001);   // SLTU
 
    $display(" back-to-back: no idle cycle between operations ");
    run_op(OP_MUL,    32'd6,          32'd7,          0, 1);
    run_op(OP_DIV,    32'd100,        32'd7,          0, 1);
    run_op(OP_REM,    32'd100,        32'd7,          0, 1);
    run_op(OP_MULH,  -32'sd12345,     32'sd678,       0, 1);
    run_op(OP_DIVU,   32'hFFFF_0000,  32'd3,          0, 1);
 
    $display("randomized (800 ops, random opcode / operands / gap)");
    for (i = 0; i < 800; i++) begin
      rop = 5'b10000 + $urandom_range(0,7);    // 10000 .. 10111
      run_op(rop, $urandom, $urandom, $urandom_range(0,2), 0);
    end
 
    $display("\nmuldiv_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
  initial begin
    #5_000_000;
    $display("[%0t] TIMEOUT", $time);
    $stop;
  end
 
endmodule
`timescale 1ns/1ps
 
module alu_tb;
 
  logic        clk, rst_n;
  logic [31:0] a, b;
  logic [4:0]  alu_op;
  logic        start;
  logic [31:0] result;
  logic        busy;
 
  integer errors = 0;
  integer tests  = 0;
 
  localparam logic [4:0] OP_ADD    = 5'b00000;
  localparam logic [4:0] OP_SUB    = 5'b00001;
  localparam logic [4:0] OP_AND    = 5'b00010;
  localparam logic [4:0] OP_OR     = 5'b00011;
  localparam logic [4:0] OP_XOR    = 5'b00100;
  localparam logic [4:0] OP_SLL    = 5'b00101;
  localparam logic [4:0] OP_SRL    = 5'b00110;
  localparam logic [4:0] OP_SRA    = 5'b00111;
  localparam logic [4:0] OP_SLT    = 5'b01000;
  localparam logic [4:0] OP_SLTU   = 5'b01001;
  localparam logic [4:0] OP_MUL    = 5'b10000;
  localparam logic [4:0] OP_MULH   = 5'b10001;
  localparam logic [4:0] OP_MULHSU = 5'b10010;
  localparam logic [4:0] OP_MULHU  = 5'b10011;
  localparam logic [4:0] OP_DIV    = 5'b10100;
  localparam logic [4:0] OP_DIVU   = 5'b10101;
  localparam logic [4:0] OP_REM    = 5'b10110;
  localparam logic [4:0] OP_REMU   = 5'b10111;
 
  alu dut (
    .clk(clk), .rst_n(rst_n),
    .a(a), .b(b), .alu_op(alu_op), .start(start),
    .result(result), .busy(busy)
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
      q = 32'hFFFF_FFFF;
      r = xa;
    end else if (sgn && xa == 32'h8000_0000 && xb == 32'hFFFF_FFFF) begin
      q = 32'h8000_0000;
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
    logic [4:0]  sh;
    sh = xb[4:0];                       // shift amount is operand modulo 32
    case (op)
      OP_ADD   : return xa + xb;
      OP_SUB   : return xa - xb;
      OP_AND   : return xa & xb;
      OP_OR    : return xa | xb;
      OP_XOR   : return xa ^ xb;
      OP_SLL   : return xa << sh;
      OP_SRL   : return xa >> sh;
      OP_SRA   : return $signed(xa) >>> sh;
      OP_SLT   : return {31'b0, $signed(xa) < $signed(xb)};
      OP_SLTU  : return {31'b0, xa < xb};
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
      OP_ADD   : return "ADD   ";  OP_SUB   : return "SUB   ";
      OP_AND   : return "AND   ";  OP_OR    : return "OR    ";
      OP_XOR   : return "XOR   ";  OP_SLL   : return "SLL   ";
      OP_SRL   : return "SRL   ";  OP_SRA   : return "SRA   ";
      OP_SLT   : return "SLT   ";  OP_SLTU  : return "SLTU  ";
      OP_MUL   : return "MUL   ";  OP_MULH  : return "MULH  ";
      OP_MULHSU: return "MULHSU";  OP_MULHU : return "MULHU ";
      OP_DIV   : return "DIV   ";  OP_DIVU  : return "DIVU  ";
      OP_REM   : return "REM   ";  OP_REMU  : return "REMU  ";
      default  : return "OTHER ";
    endcase
  endfunction
 
  task automatic run_comb (input logic [4:0] op, input logic [31:0] ta, tb,
                           input bit verbose);
    logic [31:0] exp;
    @(negedge clk);
    a = ta; b = tb; alu_op = op; start = 1'b0;
    #1;
    exp = expect_result(op, ta, tb);
    tests++;
    if (busy) begin
      $display("FAIL [%0t] %s busy asserted for a combinational op", $time, op_name(op));
      errors++;
    end
    if (result === exp) begin
      if (verbose)
        $display("PASS  %s a=%h b=%h -> %h", op_name(op), ta, tb, result);
    end else begin
      errors++;
      $display("FAIL  %s a=%h b=%h", op_name(op), ta, tb);
      $display("        got %h", result);
      $display("        exp %h", exp);
    end
  endtask
 
  task automatic run_muldiv (input logic [4:0] op, input logic [31:0] ta, tb,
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
 
  task automatic run_op (input logic [4:0] op, input logic [31:0] ta, tb,
                         input int gap, input bit verbose);
    if (op[4]) run_muldiv(op, ta, tb, gap, verbose);
    else       run_comb  (op, ta, tb, verbose);
  endtask
 
  task automatic run_guard (input logic [4:0] op);
    @(negedge clk);
    a = 32'd12; b = 32'd5; alu_op = op; start = 1'b1;
    #1;
    tests++;
    if (busy) begin
      $display("FAIL [%0t] busy asserted for base opcode %b with start high", $time, op);
      errors++;
    end
    @(negedge clk);
    start = 1'b0;
    @(negedge clk);
  endtask
 
  integer i, rsel;
  logic [4:0] rop;
  initial begin
    a = 0; b = 0; alu_op = OP_ADD; start = 0;
 
    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
 
    $display("---- directed: arithmetic ----");
    run_op(OP_ADD, 32'd5,          32'd3,          1, 1);   // 8
    run_op(OP_ADD, 32'h7FFF_FFFF,  32'd1,          1, 1);   // wraps to 80000000
    run_op(OP_SUB, 32'd5,          32'd3,          1, 1);   // 2
    run_op(OP_SUB, 32'd3,          32'd5,          1, 1);   // FFFFFFFE
    run_op(OP_SUB, 32'd7,          32'd7,          1, 1);   // 0
 
    $display("---- directed: logic (same operands, checks logic_op decode) ----");
    run_op(OP_AND, 32'hF0F0_F0F0,  32'hFF00_FF00,  1, 1);   // F000F000
    run_op(OP_OR,  32'hF0F0_F0F0,  32'hFF00_FF00,  1, 1);   // FFF0FFF0
    run_op(OP_XOR, 32'hF0F0_F0F0,  32'hFF00_FF00,  1, 1);   // 0FF00FF0
 
    $display("---- directed: shifts (checks dir / arith / b[4:0]) ----");
    run_op(OP_SLL, 32'h0000_0001,  32'd4,          1, 1);   // 00000010
    run_op(OP_SRL, 32'h8000_0000,  32'd4,          1, 1);   // 08000000
    run_op(OP_SRA, 32'h8000_0000,  32'd4,          1, 1);   // F8000000  <- sign fill
    run_op(OP_SRA, 32'h7FFF_FFFF,  32'd4,          1, 1);   // 07FFFFFF  <- zero fill
    run_op(OP_SLL, 32'h0000_0001,  32'd0,          1, 1);   // unchanged
    run_op(OP_SLL, 32'h0000_0001,  32'd31,         1, 1);   // 80000000
    run_op(OP_SLL, 32'h0000_0001,  32'd33,         1, 1);   // == shift by 1
    run_op(OP_SRL, 32'hFFFF_FFFF,  32'd32,         1, 1);   // == shift by 0
 
    $display("---- directed: compares (same operands, checks unsigned_cmp) ----");
    run_op(OP_SLT,  32'hFFFF_FFFF, 32'd1,          1, 1);   // 1   (-1 < 1)
    run_op(OP_SLTU, 32'hFFFF_FFFF, 32'd1,          1, 1);   // 0   (huge > 1)
    run_op(OP_SLT,  32'd1,         32'hFFFF_FFFF,  1, 1);   // 0
    run_op(OP_SLTU, 32'd1,         32'hFFFF_FFFF,  1, 1);   // 1
    run_op(OP_SLT,  32'd7,         32'd7,          1, 1);   // 0  (equal)
 
    $display("---- directed: multiply ----");
    run_op(OP_MUL,    32'd3,         32'd5,         1, 1);
    run_op(OP_MULH,   32'hFFFF_FFFF, 32'hFFFF_FFFF, 1, 1);
    run_op(OP_MULHSU, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1, 1);
    run_op(OP_MULHU,  32'hFFFF_FFFF, 32'hFFFF_FFFF, 1, 1);
 
    $display("---- directed: divide, incl. edge cases ----");
    run_op(OP_DIV,  -32'sd7,        32'sd2,         1, 1);   // -3
    run_op(OP_DIVU,  32'd7,         32'd2,          1, 1);   // 3
    run_op(OP_REM,  -32'sd7,        32'sd2,         1, 1);   // -1
    run_op(OP_REMU,  32'd7,         32'd2,          1, 1);   // 1
    run_op(OP_DIV,   32'd5,         32'd0,          1, 1);   // FFFFFFFF
    run_op(OP_REM,   32'd5,         32'd0,          1, 1);   // 5
    run_op(OP_DIV,   32'h8000_0000, 32'hFFFF_FFFF,  1, 1);   // 80000000
    run_op(OP_REM,   32'h8000_0000, 32'hFFFF_FFFF,  1, 1);   // 0
 
    $display("---- guard: base opcodes must not start the mul/div unit ----");
    run_guard(OP_ADD);
    run_guard(OP_SUB);
    run_guard(OP_SLL);    // bit 2 set, bit 4 clear
    run_guard(OP_SRA);    // bits 2,1,0 set, bit 4 clear
    run_guard(OP_SLTU);
 
    $display("---- interleaved: base op immediately after a divide ----");
    run_op(OP_DIV, 32'd100, 32'd7, 0, 1);
    run_op(OP_ADD, 32'd100, 32'd7, 0, 1);
    run_op(OP_REM, 32'd100, 32'd7, 0, 1);
    run_op(OP_XOR, 32'd100, 32'd7, 0, 1);
    run_op(OP_MUL, 32'd100, 32'd7, 0, 1);
 
    $display("---- randomized (1000 ops across all 18 operations) ----");
    for (i = 0; i < 1000; i++) begin
      rsel = $urandom_range(0, 17);
      if (rsel < 10) rop = 5'b00000 + rsel;
      else           rop = 5'b10000 + (rsel - 10);
      run_op(rop, $urandom, $urandom, $urandom_range(0,2), 0);
    end
 
    $display("\n==== alu_tb: %0d tests, %0d failures ====", tests, errors);
    if (errors == 0) $display("**** ALL TESTS PASSED ****");
    else             $display("**** %0d FAILURES ****", errors);
    $finish;
  end
 
  initial begin
    #10_000_000;
    $display("[%0t] GLOBAL TIMEOUT - simulation did not finish", $time);
    $finish;
  end
 
endmodule
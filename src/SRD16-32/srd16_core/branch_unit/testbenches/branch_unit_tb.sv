`timescale 1ns/1ps
 
module branch_unit_tb;
 
  logic [31:0] rs1_val, rs2_val;
  logic        is_branch, bne, is_jump, jalr;
  logic [1:0]  pc_sel;
  logic        taken, flush;
 
  integer errors = 0, tests = 0;
 
  localparam logic [1:0] SEL_SEQ    = 2'b00;
  localparam logic [1:0] SEL_BRANCH = 2'b01;
  localparam logic [1:0] SEL_JALR   = 2'b10;
 
  branch_unit dut (
    .rs1_val(rs1_val), .rs2_val(rs2_val),
    .is_branch(is_branch), .bne(bne), .is_jump(is_jump), .jalr(jalr),
    .pc_sel(pc_sel), .taken(taken), .flush(flush)
  );
 
  task automatic chk(input string tag,
                     input logic [31:0] a, b,
                     input logic ib, bn, ij, jr,
                     input logic [1:0] exp_sel,
                     input logic exp_taken);
    rs1_val = a; rs2_val = b;
    is_branch = ib; bne = bn; is_jump = ij; jalr = jr;
    #1;
    tests++;
    if (taken !== exp_taken || pc_sel !== exp_sel || flush !== exp_taken) begin
      errors++;
      $display("FAIL %-34s  is_branch=%b bne=%b is_jump=%b jalr=%b  rs1=%h rs2=%h",
               tag, ib, bn, ij, jr, a, b);
      $display("        taken  got %b  exp %b", taken,  exp_taken);
      $display("        pc_sel got %b exp %b", pc_sel, exp_sel);
      $display("        flush  got %b  exp %b", flush,  exp_taken);
    end
    if (pc_sel === 2'b11) begin
      errors++;
      $display("FAIL %-34s emitted illegal pc_sel = 11", tag);
    end
  endtask
 
  task automatic t_none(input logic [31:0] a, b, input logic [1:0] es,
                        input logic et, input string tag);
    chk(tag, a, b, 1'b0, 1'b0, 1'b0, 1'b0, es, et);
  endtask
  task automatic t_beq (input logic [31:0] a, b, input logic [1:0] es,
                        input logic et, input string tag);
    chk(tag, a, b, 1'b1, 1'b0, 1'b0, 1'b0, es, et);
  endtask
  task automatic t_bne (input logic [31:0] a, b, input logic [1:0] es,
                        input logic et, input string tag);
    chk(tag, a, b, 1'b1, 1'b1, 1'b0, 1'b0, es, et);
  endtask
  task automatic t_jal (input logic [31:0] a, b, input logic [1:0] es,
                        input logic et, input string tag);
    chk(tag, a, b, 1'b0, 1'b0, 1'b1, 1'b0, es, et);
  endtask
  task automatic t_jalr(input logic [31:0] a, b, input logic [1:0] es,
                        input logic et, input string tag);
    chk(tag, a, b, 1'b0, 1'b0, 1'b1, 1'b1, es, et);
  endtask
 
  integer i, pick;
  logic [31:0] a, b;
  logic eq;
 
  initial begin
    //                    rs1          rs2          pc_sel      taken
    t_none (32'd7,        32'd7,       SEL_SEQ,    1'b0, "non-control, equal");
    t_none (32'd7,        32'd9,       SEL_SEQ,    1'b0, "non-control, differ");
 
    t_beq  (32'd7,        32'd7,       SEL_BRANCH, 1'b1, "BEQ,  equal   -> taken");
    t_beq  (32'd7,        32'd9,       SEL_SEQ,    1'b0, "BEQ,  differ  -> not taken");
 
    t_bne  (32'd7,        32'd7,       SEL_SEQ,    1'b0, "BNE,  equal   -> not taken");
    t_bne  (32'd7,        32'd9,       SEL_BRANCH, 1'b1, "BNE,  differ  -> taken");
 
    t_jal  (32'd7,        32'd7,       SEL_BRANCH, 1'b1, "JAL,  equal   -> taken");
    t_jal  (32'd7,        32'd9,       SEL_BRANCH, 1'b1, "JAL,  differ  -> taken");
 
    t_jalr (32'd7,        32'd7,       SEL_JALR,   1'b1, "JALR, equal   -> taken");
    t_jalr (32'd7,        32'd9,       SEL_JALR,   1'b1, "JALR, differ  -> taken");
 
    t_jal (32'h0000_0000, 32'hFFFF_FFFF, SEL_BRANCH, 1'b1, "JAL  0 vs -1");
    t_jal (32'hFFFF_FFFF, 32'hFFFF_FFFF, SEL_BRANCH, 1'b1, "JAL  -1 vs -1");
    t_jal (32'h8000_0000, 32'h7FFF_FFFF, SEL_BRANCH, 1'b1, "JAL  min vs max");
    t_jalr(32'h0000_0000, 32'hFFFF_FFFF, SEL_JALR,   1'b1, "JALR 0 vs -1");
    t_jalr(32'hDEAD_BEEF, 32'hDEAD_BEEF, SEL_JALR,   1'b1, "JALR equal");
 
    t_none(32'h0000_0000, 32'h0000_0000, SEL_SEQ, 1'b0, "add, operands equal");
    t_none(32'hFFFF_FFFF, 32'hFFFF_FFFF, SEL_SEQ, 1'b0, "add, both -1");
    t_none(32'hDEAD_BEEF, 32'h0000_0000, SEL_SEQ, 1'b0, "add, operands differ");
 
    for (i = 0; i < 32; i++) begin
      t_beq(32'h0000_0000, (32'h1 << i), SEL_SEQ,    1'b0,
            $sformatf("BEQ 0 vs bit%0d set", i));
      t_bne(32'h0000_0000, (32'h1 << i), SEL_BRANCH, 1'b1,
            $sformatf("BNE 0 vs bit%0d set", i));
      t_beq((32'h1 << i), (32'h1 << i), SEL_BRANCH, 1'b1,
            $sformatf("BEQ bit%0d both", i));
      t_beq(32'hFFFF_FFFF, ~(32'h1 << i), SEL_SEQ,   1'b0,
            $sformatf("BEQ -1 vs bit%0d clear", i));
    end
 
    t_beq(32'h0000_0000, 32'h0000_0000, SEL_BRANCH, 1'b1, "BEQ 0 == 0");
    t_beq(32'hFFFF_FFFF, 32'hFFFF_FFFF, SEL_BRANCH, 1'b1, "BEQ -1 == -1");
    t_beq(32'h8000_0000, 32'h8000_0000, SEL_BRANCH, 1'b1, "BEQ min == min");
    t_beq(32'h8000_0000, 32'h0000_0000, SEL_SEQ,    1'b0, "BEQ sign bit only");
    t_beq(32'h7FFF_FFFF, 32'h8000_0000, SEL_SEQ,    1'b0, "BEQ max vs min");
    t_beq(32'hFFFF_FFFF, 32'hFFFF_FFFE, SEL_SEQ,    1'b0, "BEQ -1 vs -2");
    t_bne(32'h0000_0000, 32'h0000_0000, SEL_SEQ,    1'b0, "BNE 0 == 0");
    t_bne(32'h8000_0000, 32'h7FFF_FFFF, SEL_BRANCH, 1'b1, "BNE min vs max");
 
    t_bne(32'h0000_0001, 32'h0000_0000, SEL_BRANCH, 1'b1, "BNE slt-result=1 vs r0");
    t_bne(32'h0000_0000, 32'h0000_0000, SEL_SEQ,    1'b0, "BNE slt-result=0 vs r0");
    t_beq(32'h0000_0000, 32'h0000_0000, SEL_BRANCH, 1'b1, "BEQ slt-result=0 vs r0");
    t_beq(32'h0000_0001, 32'h0000_0000, SEL_SEQ,    1'b0, "BEQ slt-result=1 vs r0");
 
    t_beq (32'd5, 32'd5, SEL_BRANCH, 1'b1, "BEQ taken");
    t_jalr(32'd5, 32'd5, SEL_JALR,   1'b1, "then JALR");
    t_beq (32'd5, 32'd5, SEL_BRANCH, 1'b1, "BEQ taken repeat");
    t_none(32'd5, 32'd5, SEL_SEQ,    1'b0, "then non-control");
    t_beq (32'd5, 32'd5, SEL_BRANCH, 1'b1, "BEQ taken repeat 2");
    t_bne (32'd5, 32'd5, SEL_SEQ,    1'b0, "BNE not taken");
    t_jal (32'd5, 32'd5, SEL_BRANCH, 1'b1, "then JAL");
    t_bne (32'd5, 32'd5, SEL_SEQ,    1'b0, "BNE not taken repeat");
 
    for (i = 0; i < 4000; i++) begin
      a  = $urandom;
      b  = ($urandom_range(0, 1)) ? a : $urandom;
      eq = (a == b);
      pick = $urandom_range(0, 4);
      case (pick)
        0: t_none(a, b, SEL_SEQ, 1'b0, "rand non-control");
        1: t_beq (a, b, eq  ? SEL_BRANCH : SEL_SEQ, eq  ? 1'b1 : 1'b0, "rand BEQ");
        2: t_bne (a, b, !eq ? SEL_BRANCH : SEL_SEQ, !eq ? 1'b1 : 1'b0, "rand BNE");
        3: t_jal (a, b, SEL_BRANCH, 1'b1, "rand JAL");
        4: t_jalr(a, b, SEL_JALR,   1'b1, "rand JALR");
      endcase
    end
 
    $display("\n branch_unit_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
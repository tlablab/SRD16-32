`timescale 1ns/1ps
 
module instr_decoder_tb;
  import srd16_pkg::*;
 
  logic [31:0] instr;
  logic [4:0]  alu_op;
  logic        alu_src, mem_read, mem_write, reg_write;
  logic [1:0]  wb_sel;
  logic        is_branch, is_jump, jalr, bne, illegal;
 
  integer errors = 0, tests = 0;
 
  instr_decoder dut (
    .instr(instr),
    .alu_op(alu_op), .alu_src(alu_src),
    .mem_read(mem_read), .mem_write(mem_write), .reg_write(reg_write),
    .wb_sel(wb_sel),
    .is_branch(is_branch), .is_jump(is_jump), .jalr(jalr),
    .bne(bne), .illegal(illegal)
  );
 
  function automatic logic [31:0] enc_r
      (input logic [4:0] funct5, input logic [3:0] rd, rs1, rs2);
    logic [31:0] w; w = '0;
    w[4:0] = OP;  w[8:5] = rd;  w[12:9] = rs1;  w[16:13] = rs2;  w[21:17] = funct5;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_op_imm
      (input logic [3:0] funct4, rd, rs1, input logic [11:0] imm12);
    logic [31:0] w; w = '0;
    w[4:0] = OP_IMM;  w[8:5] = rd;  w[12:9] = rs1;  w[16:13] = funct4;  w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_lw
      (input logic [3:0] rd, rs1, input logic [11:0] imm12);
    logic [31:0] w; w = '0;
    w[4:0] = LW;  w[8:5] = rd;  w[12:9] = rs1;  w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_sw
      (input logic [3:0] rs1, rs2, input logic [11:0] imm12);
    logic [31:0] w; w = '0;
    w[4:0] = SW;  w[12:9] = rs1;  w[16:13] = rs2;  w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_br
      (input logic bne_bit, input logic [3:0] rs1, rs2, input logic [11:0] off12);
    logic [31:0] w; w = '0;
    w[4:0] = BR;  w[12:9] = rs1;  w[16:13] = rs2;  w[17] = bne_bit;  w[31:20] = off12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_jalr
      (input logic [3:0] rd, rs1, input logic [11:0] imm12);
    logic [31:0] w; w = '0;
    w[4:0] = JALR;  w[8:5] = rd;  w[12:9] = rs1;  w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_lui
      (input logic [3:0] rd, input logic [19:0] imm20);
    logic [31:0] w; w = '0;
    w[4:0] = LUI;  w[8:5] = rd;  w[31:12] = imm20;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_jal
      (input logic [3:0] rd, input logic [19:0] off20);
    logic [31:0] w; w = '0;
    w[4:0] = JAL;  w[8:5] = rd;  w[31:12] = off20;
    return w;
  endfunction
 
  typedef struct packed {
    logic [4:0] alu_op;
    logic       alu_src;
    logic       mem_read;
    logic       mem_write;
    logic       reg_write;
    logic [1:0] wb_sel;
    logic       is_branch;
    logic       is_jump;
    logic       jalr;
    logic       bne;
    logic       illegal;
  } ctrl_t;
 
  function automatic ctrl_t dec_expected(input logic [31:0] w);
    ctrl_t c;
    c.alu_op    = F_ADD;
    c.alu_src   = 1'b1;
    c.mem_read  = 1'b0;
    c.mem_write = 1'b0;
    c.reg_write = 1'b0;
    c.wb_sel    = 2'b00;
    c.is_branch = 1'b0;
    c.is_jump   = 1'b0;
    c.jalr      = 1'b0;
    c.bne       = 1'b0;
    c.illegal   = 1'b0;
    case (w[4:0])
      OP:      begin c.alu_op = w[21:17];         c.alu_src = 1'b0; c.reg_write = 1'b1; end
      OP_IMM:  begin c.alu_op = {1'b0, w[16:13]}; c.alu_src = 1'b1; c.reg_write = 1'b1; end
      LW:      begin c.mem_read  = 1'b1; c.reg_write = 1'b1; c.wb_sel = 2'b01; end
      SW:      begin c.mem_write = 1'b1; end
      LUI:     begin c.reg_write = 1'b1; c.wb_sel = 2'b00; end
      BR:      begin c.is_branch = 1'b1; c.bne = w[17]; end
      JAL:     begin c.is_jump = 1'b1; c.reg_write = 1'b1; c.wb_sel = 2'b10; end
      JALR:    begin c.is_jump = 1'b1; c.jalr = 1'b1; c.reg_write = 1'b1; c.wb_sel = 2'b10; end
      default: c.illegal = 1'b1;
    endcase
    return c;
  endfunction
 
  function automatic bit care_alu(input logic [4:0] op);
    return (op == OP) || (op == OP_IMM) || (op == LW) || (op == SW) ||
           (op == JALR) || (op == LUI);
  endfunction
 
  function automatic bit care_wb(input logic [4:0] op);
    return (op == OP) || (op == OP_IMM) || (op == LW) || (op == LUI) ||
           (op == JAL) || (op == JALR);
  endfunction
 
  task automatic chk(input string tag, input logic [31:0] w);
    ctrl_t e;
    bit    bad;
    instr = w;
    #1;
    e   = dec_expected(w);
    bad = 1'b0;
    tests++;
 
    if (mem_read  !== e.mem_read ) bad = 1'b1;
    if (mem_write !== e.mem_write) bad = 1'b1;
    if (reg_write !== e.reg_write) bad = 1'b1;
    if (is_branch !== e.is_branch) bad = 1'b1;
    if (is_jump   !== e.is_jump  ) bad = 1'b1;
    if (jalr      !== e.jalr     ) bad = 1'b1;
    if (illegal   !== e.illegal  ) bad = 1'b1;
    if (care_alu(w[4:0]) && (alu_op  !== e.alu_op )) bad = 1'b1;
    if (care_alu(w[4:0]) && (alu_src !== e.alu_src)) bad = 1'b1;
    if (care_wb (w[4:0]) && (wb_sel  !== e.wb_sel )) bad = 1'b1;
    if ((w[4:0] == BR)   && (bne     !== e.bne    )) bad = 1'b1;
 
    if (bad) begin
      errors++;
      $display("FAIL %-24s instr=%h  opcode=%b", tag, w, w[4:0]);
      $display("        field      got   exp");
      $display("        alu_op     %b %b %s", alu_op, e.alu_op,
               care_alu(w[4:0]) ? "" : "(dont-care)");
      $display("        alu_src        %b     %b %s", alu_src, e.alu_src,
               care_alu(w[4:0]) ? "" : "(dont-care)");
      $display("        mem_read       %b     %b", mem_read,  e.mem_read);
      $display("        mem_write      %b     %b", mem_write, e.mem_write);
      $display("        reg_write      %b     %b", reg_write, e.reg_write);
      $display("        wb_sel        %b    %b %s", wb_sel, e.wb_sel,
               care_wb(w[4:0]) ? "" : "(dont-care)");
      $display("        is_branch      %b     %b", is_branch, e.is_branch);
      $display("        is_jump        %b     %b", is_jump,   e.is_jump);
      $display("        jalr           %b     %b", jalr,      e.jalr);
      $display("        bne            %b     %b %s", bne, e.bne,
               (w[4:0] == BR) ? "" : "(dont-care)");
      $display("        illegal        %b     %b", illegal,   e.illegal);
    end
  endtask
 
  integer i, f;
  logic [4:0] op;
  logic [31:0] rw;
 
  initial begin
    instr = '0;
 
    chk("add  r1,r2,r3",    enc_r     (F_ADD, 4'd1, 4'd2, 4'd3));
    chk("addi r1,r2,5",     enc_op_imm(4'h0,  4'd1, 4'd2, 12'd5));
    chk("lw   r3,8(r1)",    enc_lw    (4'd3,  4'd1, 12'd8));
    chk("sw   r5,-8(r1)",   enc_sw    (4'd1,  4'd5, 12'hFF8));
    chk("lui  r1,0xDEADB",  enc_lui   (4'd1,  20'hDEADB));
    chk("beq  r1,r2,+4",    enc_br    (1'b0,  4'd1, 4'd2, 12'd4));
    chk("bne  r1,r2,-4",    enc_br    (1'b1,  4'd1, 4'd2, 12'hFFC));
    chk("jal  r1,+16",      enc_jal   (4'd1,  20'd16));
    chk("jalr r1,0(r2)",    enc_jalr  (4'd1,  4'd2, 12'd0));
 
    chk("add",    enc_r(F_ADD,    4'd1, 4'd2, 4'd3));
    chk("sub",    enc_r(F_SUB,    4'd1, 4'd2, 4'd3));
    chk("and",    enc_r(F_AND,    4'd1, 4'd2, 4'd3));
    chk("or",     enc_r(F_OR,     4'd1, 4'd2, 4'd3));
    chk("xor",    enc_r(F_XOR,    4'd1, 4'd2, 4'd3));
    chk("sll",    enc_r(F_SLL,    4'd1, 4'd2, 4'd3));
    chk("srl",    enc_r(F_SRL,    4'd1, 4'd2, 4'd3));
    chk("sra",    enc_r(F_SRA,    4'd1, 4'd2, 4'd3));
    chk("slt",    enc_r(F_SLT,    4'd1, 4'd2, 4'd3));
    chk("sltu",   enc_r(F_SLTU,   4'd1, 4'd2, 4'd3));
    chk("mul",    enc_r(F_MUL,    4'd1, 4'd2, 4'd3));
    chk("mulh",   enc_r(F_MULH,   4'd1, 4'd2, 4'd3));
    chk("mulhsu", enc_r(F_MULHSU, 4'd1, 4'd2, 4'd3));
    chk("mulhu",  enc_r(F_MULHU,  4'd1, 4'd2, 4'd3));
    chk("div",    enc_r(F_DIV,    4'd1, 4'd2, 4'd3));
    chk("divu",   enc_r(F_DIVU,   4'd1, 4'd2, 4'd3));
    chk("rem",    enc_r(F_REM,    4'd1, 4'd2, 4'd3));
    chk("remu",   enc_r(F_REMU,   4'd1, 4'd2, 4'd3));
 
    for (f = 0; f < 16; f++)
      chk($sformatf("op_imm funct=%0d", f), enc_op_imm(f[3:0], 4'd1, 4'd2, 12'd7));
 
    chk("beq (bit17=0)", enc_br(1'b0, 4'd1, 4'd2, 12'd8));
    chk("bne (bit17=1)", enc_br(1'b1, 4'd1, 4'd2, 12'd8));
 
    chk("sw  rd-slot=F", enc_sw(4'd1, 4'd5, 12'h7FF));
    chk("beq rd-slot=F", enc_br(1'b0, 4'hF, 4'hF, 12'h7FF));
 
    for (i = 8; i < 32; i++) begin
      op = i[4:0];
      rw = $urandom;
      rw[4:0] = op;
      chk($sformatf("undefined opcode %0d", i), rw);
      if (reg_write !== 1'b0 || mem_write !== 1'b0) begin
        errors++;
        $display("FAIL undefined opcode %0d has side effects: reg_write=%b mem_write=%b",
                 i, reg_write, mem_write);
      end
    end
 
    chk("lw  (fresh)",       enc_lw (4'd3, 4'd1, 12'd8));
    chk("sw  (after lw)",    enc_sw (4'd1, 4'd5, 12'd8));   // mem_read must drop
    chk("add (after sw)",    enc_r  (F_ADD, 4'd1, 4'd2, 4'd3)); // mem_write must drop
    chk("lw  (repeat)",      enc_lw (4'd3, 4'd1, 12'd8));
    chk("jal (after lw)",    enc_jal(4'd1, 20'd16));        // mem_read must drop
    chk("beq (after jal)",   enc_br (1'b0, 4'd1, 4'd2, 12'd4)); // is_jump must drop
    chk("jalr (after beq)",  enc_jalr(4'd1, 4'd2, 12'd0));  // is_branch must drop
    chk("add (after jalr)",  enc_r  (F_ADD, 4'd1, 4'd2, 4'd3)); // jalr must drop
 
    for (i = 0; i < 2000; i++) begin
      rw      = $urandom;
      rw[4:0] = $urandom_range(0, 7);
      chk("random-legal", rw);
    end
 
    for (i = 0; i < 1000; i++) chk("random-any", $urandom);
 
    $display("\n instr_decoder_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
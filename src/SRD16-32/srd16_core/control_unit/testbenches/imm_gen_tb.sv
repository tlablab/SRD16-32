`timescale 1ns/1ps
 
module imm_gen_tb;
  import srd16_pkg::*;
 
  logic [31:0] instr;
  logic [31:0] imm;
 
  integer errors = 0, tests = 0;
 
  imm_gen dut (.instr(instr), .imm(imm));
 
 
  function automatic logic [31:0] enc_r
      (input logic [4:0] funct5, input logic [3:0] rd, rs1, rs2);
    logic [31:0] w;
    w = '0;
    w[4:0]   = OP;
    w[8:5]   = rd;
    w[12:9]  = rs1;
    w[16:13] = rs2;
    w[21:17] = funct5;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_op_imm
      (input logic [3:0] funct4, rd, rs1, input logic [11:0] imm12);
    logic [31:0] w;
    w = '0;
    w[4:0]   = OP_IMM;
    w[8:5]   = rd;
    w[12:9]  = rs1;
    w[16:13] = funct4;
    w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_lw
      (input logic [3:0] rd, rs1, input logic [11:0] imm12);
    logic [31:0] w;
    w = '0;
    w[4:0]   = LW;
    w[8:5]   = rd;
    w[12:9]  = rs1;
    w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_sw
      (input logic [3:0] rs1, rs2, input logic [11:0] imm12);
    logic [31:0] w;
    w = '0;
    w[4:0]   = SW;
    w[12:9]  = rs1;
    w[16:13] = rs2;
    w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_br
      (input logic bne_bit, input logic [3:0] rs1, rs2, input logic [11:0] off12);
    logic [31:0] w;
    w = '0;
    w[4:0]   = BR;
    w[12:9]  = rs1;
    w[16:13] = rs2;
    w[17]    = bne_bit;
    w[31:20] = off12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_jalr
      (input logic [3:0] rd, rs1, input logic [11:0] imm12);
    logic [31:0] w;
    w = '0;
    w[4:0]   = JALR;
    w[8:5]   = rd;
    w[12:9]  = rs1;
    w[31:20] = imm12;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_lui
      (input logic [3:0] rd, input logic [19:0] imm20);
    logic [31:0] w;
    w = '0;
    w[4:0]   = LUI;
    w[8:5]   = rd;
    w[31:12] = imm20;
    return w;
  endfunction
 
  function automatic logic [31:0] enc_jal
      (input logic [3:0] rd, input logic [19:0] off20);
    logic [31:0] w;
    w = '0;
    w[4:0]   = JAL;
    w[8:5]   = rd;
    w[31:12] = off20;
    return w;
  endfunction
 
  function automatic logic [31:0] imm_expected(input logic [31:0] w);
    case (w[4:0])
      OP_IMM, LW, SW, BR, JALR: return {{20{w[31]}}, w[31:20]};  // 12-bit signed
      JAL:                      return {{12{w[31]}}, w[31:12]};  // 20-bit signed
      LUI:                      return {w[31:12], 12'b0};        // 20-bit, shifted
      default:                  return 32'b0;                    // OP: no immediate
    endcase
  endfunction
 
  task automatic chk(input string tag, input logic [31:0] w);
    logic [31:0] exp;
    instr = w;
    #1;
    exp = imm_expected(w);
    tests++;
    if (imm !== exp) begin
      errors++;
      $display("FAIL %-22s instr=%h", tag, w);
      $display("        got %h", imm);
      $display("        exp %h", exp);
    end
  endtask
 
  integer i;
  logic [31:0] rw;
 
  initial begin
    instr = '0;
 
    chk("addi imm=0",     enc_op_imm(4'h0, 4'd1, 4'd2, 12'h000));  // 00000000
    chk("addi imm=1",     enc_op_imm(4'h0, 4'd1, 4'd2, 12'h001));  // 00000001
    chk("addi imm=+2047", enc_op_imm(4'h0, 4'd1, 4'd2, 12'h7FF));  // 000007FF max pos
    chk("addi imm=-2048", enc_op_imm(4'h0, 4'd1, 4'd2, 12'h800));  // FFFFF800 min neg
    chk("addi imm=-1",    enc_op_imm(4'h0, 4'd1, 4'd2, 12'hFFF));  // FFFFFFFF
    chk("addi imm=-5",    enc_op_imm(4'h0, 4'd1, 4'd2, 12'hFFB));  // FFFFFFFB
    chk("addi imm=0x123", enc_op_imm(4'h0, 4'd1, 4'd2, 12'h123));  // 00000123
 
    chk("lw   imm=-8",  enc_lw  (4'd3, 4'd1,       12'hFF8));
    chk("sw   imm=-8",  enc_sw  (4'd1, 4'd5,       12'hFF8));
    chk("br   off=-8",  enc_br  (1'b0, 4'd1, 4'd2, 12'hFF8));
    chk("jalr imm=-8",  enc_jalr(4'd3, 4'd1,       12'hFF8));
    chk("addi imm=-8",  enc_op_imm(4'h0, 4'd3, 4'd1, 12'hFF8));
 
    chk("addi rs/rd=F imm=0", enc_op_imm(4'hF, 4'hF, 4'hF, 12'h000));
    chk("sw   rs/rd=F imm=0", enc_sw  (4'hF, 4'hF,        12'h000));
    chk("br   rs=F bne off=0",enc_br  (1'b1, 4'hF, 4'hF,  12'h000));
    chk("jalr rs/rd=F imm=0", enc_jalr(4'hF, 4'hF,        12'h000));
    chk("lui  rd=F imm=0",    enc_lui (4'hF,              20'h00000));
    chk("jal  rd=F off=0",    enc_jal (4'hF,              20'h00000));
 
    chk("jal off=0",       enc_jal(4'd1, 20'h00000));  // 00000000
    chk("jal off=1",       enc_jal(4'd1, 20'h00001));  // 00000001
    chk("jal off=+524287", enc_jal(4'd1, 20'h7FFFF));  // 0007FFFF max pos
    chk("jal off=-524288", enc_jal(4'd1, 20'h80000));  // FFF80000 min neg
    chk("jal off=-1",      enc_jal(4'd1, 20'hFFFFF));  // FFFFFFFF
    chk("jal off=-2",      enc_jal(4'd1, 20'hFFFFE));  // FFFFFFFE
 
    chk("lui 0x00000", enc_lui(4'd1, 20'h00000));      // 00000000
    chk("lui 0x00001", enc_lui(4'd1, 20'h00001));      // 00001000
    chk("lui 0xDEADB", enc_lui(4'd1, 20'hDEADB));      // DEADB000
    chk("lui 0xFFFFF", enc_lui(4'd1, 20'hFFFFF));      // FFFFF000
    chk("lui 0x80000", enc_lui(4'd1, 20'h80000));      // 80000000
 
    chk("lui 0xDEADC",  enc_lui(4'd1, 20'hDEADC));
    chk("addi -0x111",  enc_op_imm(4'h0, 4'd1, 4'd1, 12'hEEF));
 
    chk("add  r1,r2,r3", enc_r(F_ADD,  4'd1, 4'd2, 4'd3));
    chk("mul  r1,r2,r3", enc_r(F_MUL,  4'd1, 4'd2, 4'd3));
    chk("sub  rs/rd=F",  enc_r(F_SUB,  4'hF, 4'hF, 4'hF));
 
    for (i = 0; i < 2000; i++) begin
      rw       = $urandom;
      rw[4:0]  = $urandom_range(0, 7);
      chk("random", rw);
    end
 
    for (i = 0; i < 1000; i++) chk("random-any", $urandom);
 
    $display("\n imm_gen_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
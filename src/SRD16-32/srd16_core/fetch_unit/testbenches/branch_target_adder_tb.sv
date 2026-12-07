`timescale 1ns/1ps
 
module branch_target_adder_tb;
 
  logic [31:0] pc, imm;
  logic [31:0] target;
 
  integer errors = 0, tests = 0;
 
  branch_target_adder dut (.pc(pc), .imm(imm), .target(target));
 
  task automatic chk(input logic [31:0] p, i, exp, input string tag);
    pc = p; imm = i;
    #1;
    tests++;
    if (target !== exp) begin
      errors++;
      $display("FAIL %-30s pc=%h imm=%h (%0d instrs)",
               tag, p, i, $signed(i));
      $display("        got %h", target);
      $display("        exp %h", exp);
    end
  endtask
 
  integer i;
  logic [31:0] rp, ri, exp;
 
  initial begin
    chk(32'h0000_0000, 32'h0000_0000, 32'h0000_0000, "pc=0    off=0");
    chk(32'h0000_0100, 32'h0000_0000, 32'h0000_0100, "pc=0x100 off=0");
    chk(32'hDEAD_BEE0, 32'h0000_0000, 32'hDEAD_BEE0, "pc=big  off=0");
 
    chk(32'h0000_0100, 32'h0000_0001, 32'h0000_0104, "off=+1  -> +4 bytes");
    chk(32'h0000_0100, 32'hFFFF_FFFF, 32'h0000_00FC, "off=-1  -> -4 bytes");
    chk(32'h0000_0100, 32'h0000_0002, 32'h0000_0108, "off=+2  -> +8 bytes");
    chk(32'h0000_0100, 32'hFFFF_FFFE, 32'h0000_00F8, "off=-2  -> -8 bytes");
    chk(32'h0000_0100, 32'h0000_0004, 32'h0000_0110, "off=+4  -> +16 bytes");
    chk(32'h0000_0100, 32'hFFFF_FFFC, 32'h0000_00F0, "off=-4  -> -16 bytes");
 
    chk(32'h0000_0020, 32'hFFFF_FFFC, 32'h0000_0010, "branch@0x20 off=-4 -> 0x10");
    chk(32'h0000_0020, 32'h0000_0003, 32'h0000_002C, "branch@0x20 off=+3 -> 0x2C");
 
    chk(32'h0000_1000, 32'h0000_07FF, 32'h0000_2FFC, "off=+2047 (max fwd)");
    chk(32'h0000_1000, 32'hFFFF_F800, 32'hFFFF_F000, "off=-2048 (max back)");
    chk(32'h0001_0000, 32'h0000_07FF, 32'h0001_1FFC, "+2047 from 0x10000");
    chk(32'h0001_0000, 32'hFFFF_F800, 32'h0000_E000, "-2048 from 0x10000");
 
    chk(32'h0010_0000, 32'h0007_FFFF, 32'h002F_FFFC, "off=+524287 (max fwd)");
    chk(32'h0010_0000, 32'hFFF8_0000, 32'hFFF0_0000, "off=-524288 (max back)");
    chk(32'h0020_0000, 32'h0007_FFFF, 32'h003F_FFFC, "+524287 from 0x200000");
    chk(32'h0020_0000, 32'hFFF8_0000, 32'h0000_0000, "-524288 from 0x200000");
 
    chk(32'hFFFF_FFF0, 32'h0000_0008, 32'h0000_0010, "wrap past top");
    chk(32'h0000_0010, 32'hFFFF_FFFC, 32'h0000_0000, "back to zero");
    chk(32'h0000_0000, 32'hFFFF_FFFF, 32'hFFFF_FFFC, "wrap below zero");
 
    chk(32'h0000_0000, 32'h0000_0001, 32'h0000_0004, "0x0 off=+1");
    chk(32'h0000_0000, 32'h0000_0010, 32'h0000_0040, "0x0 off=+16");
 
    chk(32'h0000_0200, 32'h0000_0003, 32'h0000_020C, "off=+3  -> +12 bytes");
    chk(32'h0000_0200, 32'h0000_0005, 32'h0000_0214, "off=+5  -> +20 bytes");
    chk(32'h0000_0200, 32'hFFFF_FFFB, 32'h0000_01EC, "off=-5  -> -20 bytes");
 
    for (i = 0; i < 200; i++) begin
      rp = {$urandom} & 32'hFFFF_FFFC;      // aligned pc
      ri = $urandom;
      pc = rp; imm = ri; #1;
      tests++;
      if (target[1:0] !== 2'b00) begin
        errors++;
        $display("FAIL alignment  pc=%h imm=%h -> target=%h (not word aligned)",
                 rp, ri, target);
      end
    end
    
    for (i = 0; i < 3000; i++) begin
      rp  = $urandom;
      ri  = $urandom;
      exp = rp + (ri * 4);
      chk(rp, ri, exp, "random");
    end
 
    for (i = 0; i < 2000; i++) begin
      rp  = {$urandom} & 32'hFFFF_FFFC;
      ri  = {{20{1'b0}}, 12'($urandom)};
      if (ri[11]) ri = ri | 32'hFFFF_F000;      // sign-extend
      exp = rp + (ri * 4);
      chk(rp, ri, exp, "random-12bit");
    end
 
    $display("\n branch_target_adder_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
 
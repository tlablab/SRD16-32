`timescale 1ns/1ps
 
module pc_next_mux_tb;
 
  logic [1:0]  pc_sel;
  logic [31:0] pc_plus4, branch_target, jalr_target;
  logic [31:0] pc_next;
 
  integer errors = 0, tests = 0;
 
  pc_next_mux dut (
    .pc_sel(pc_sel),
    .pc_plus4(pc_plus4), .branch_target(branch_target), .jalr_target(jalr_target),
    .pc_next(pc_next)
  );
 
  function automatic string sel_name(input logic [1:0] s);
    case (s)
      2'b00: return "pc_plus4";
      2'b01: return "branch_target";
      2'b10: return "jalr_target";
      default: return "unused(11)";
    endcase
  endfunction
 
  task automatic chk(input logic [1:0] s,
                     input logic [31:0] p4, bt, jt,
                     input logic [31:0] exp, input string tag);
    pc_sel = s; pc_plus4 = p4; branch_target = bt; jalr_target = jt;
    #1;
    tests++;
    if (pc_next !== exp) begin
      errors++;
      $display("FAIL %-24s sel=%b (%s)", tag, s, sel_name(s));
      $display("        got %h  exp %h", pc_next, exp);
      $display("        p4=%h bt=%h jt=%h", p4, bt, jt);
    end
  endtask
 
  integer i;
  logic [31:0] a, b, c;
  logic [1:0]  s;
 
  initial begin
    chk(2'b00, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h1111_1111, "sel=00 -> pc_plus4");
    chk(2'b01, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h2222_2222, "sel=01 -> branch");
    chk(2'b10, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h3333_3333, "sel=10 -> jalr");
    chk(2'b11, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h1111_1111, "sel=11 -> pc_plus4");
 
    chk(2'b00, 32'hAAAA_0000, 32'hBBBB_0000, 32'hCCCC_0000, 32'hAAAA_0000, "rot sel=00");
    chk(2'b01, 32'hBBBB_0000, 32'hCCCC_0000, 32'hAAAA_0000, 32'hCCCC_0000, "rot sel=01");
    chk(2'b10, 32'hCCCC_0000, 32'hAAAA_0000, 32'hBBBB_0000, 32'hBBBB_0000, "rot sel=10");
 
    chk(2'b00, 32'h0000_0104, 32'h0000_0080, 32'h0000_2000, 32'h0000_0104, "sequential");
    chk(2'b01, 32'h0000_0104, 32'h0000_0080, 32'h0000_2000, 32'h0000_0080, "backward branch");
    chk(2'b10, 32'h0000_0104, 32'h0000_0080, 32'h0000_2000, 32'h0000_2000, "jalr / ret");
 
    chk(2'b00, 32'h0000_0000, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 32'h0000_0000, "zero via 00");
    chk(2'b01, 32'h0000_0000, 32'hFFFF_FFFF, 32'h0000_0000, 32'hFFFF_FFFF, "all-ones via 01");
    chk(2'b10, 32'hFFFF_FFFF, 32'h0000_0000, 32'h8000_0000, 32'h8000_0000, "top bit via 10");
 
    chk(2'b01, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_1000, "branch first");
    chk(2'b00, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_0004, "then sequential");
    chk(2'b10, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_9000, "then jalr");
    chk(2'b00, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_0004, "sequential repeat");
 
    for (i = 0; i < 3000; i++) begin
      a = $urandom; b = $urandom; c = $urandom;
      s = $urandom_range(0, 3);
      case (s)
        2'b00:   chk(s, a, b, c, a, "random");
        2'b01:   chk(s, a, b, c, b, "random");
        2'b10:   chk(s, a, b, c, c, "random");
        default: chk(s, a, b, c, a, "random");
      endcase
    end
 
    $display("\n pc_next_mux_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
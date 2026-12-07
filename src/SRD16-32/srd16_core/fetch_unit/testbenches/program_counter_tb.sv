`timescale 1ns/1ps
 
module program_counter_tb;
 
  localparam logic [31:0] RESET_VECTOR = 32'h0000_0000;
 
  logic        clk, rst_n, stall;
  logic [31:0] pc_next;
  logic [31:0] pc;
 
  integer errors = 0, tests = 0;
 
  program_counter dut (
    .clk(clk), .rst_n(rst_n), .stall(stall),
    .pc_next(pc_next), .pc(pc)
  );
 
  initial clk = 1'b0;
  always #5 clk = ~clk;
 
  task automatic chk(input logic [31:0] exp, input string tag);
    tests++;
    if (pc !== exp) begin
      errors++;
      $display("FAIL %-28s pc=%h exp=%h  (stall=%b pc_next=%h)",
               tag, pc, exp, stall, pc_next);
    end
  endtask
  
  task automatic cycle(input logic [31:0] next, input logic st,
                       input logic [31:0] exp, input string tag);
    pc_next = next;
    stall   = st;
    @(negedge clk);
    chk(exp, tag);
  endtask
 
  integer i;
  logic [31:0] track;
 
  initial begin
    pc_next = 32'h0; stall = 1'b0;
 
    rst_n = 1'b0;
    @(negedge clk);
    chk(RESET_VECTOR, "in reset");
    pc_next = 32'hDEAD_BEEF;
    @(negedge clk);
    chk(RESET_VECTOR, "in reset, pc_next driven");
    rst_n = 1'b1;
 
    cycle(32'h0000_0004, 1'b0, 32'h0000_0004, "load 0x04");
    cycle(32'h0000_0008, 1'b0, 32'h0000_0008, "load 0x08");
    cycle(32'h0000_000C, 1'b0, 32'h0000_000C, "load 0x0C");
    cycle(32'h0000_0010, 1'b0, 32'h0000_0010, "load 0x10");
 
    cycle(32'hAAAA_AAAA, 1'b1, 32'h0000_0010, "stall 1");
    cycle(32'hBBBB_BBBB, 1'b1, 32'h0000_0010, "stall 2");
    cycle(32'hCCCC_CCCC, 1'b1, 32'h0000_0010, "stall 3");
    cycle(32'h0000_0014, 1'b0, 32'h0000_0014, "resume after stall");
 
    track = pc;
    for (i = 0; i < 32; i++)
      cycle($urandom, 1'b1, track, $sformatf("long stall cycle %0d", i));
    cycle(32'h0000_0018, 1'b0, 32'h0000_0018, "resume after long stall");
 
    cycle(32'h0000_1000, 1'b0, 32'h0000_1000, "branch forward");
    cycle(32'h0000_0FF0, 1'b0, 32'h0000_0FF0, "branch backward");
    cycle(32'hFFFF_FFFC, 1'b0, 32'hFFFF_FFFC, "high address");
    cycle(32'h0000_0000, 1'b0, 32'h0000_0000, "back to zero");
 
    cycle(32'h0000_2000, 1'b0, 32'h0000_2000, "set up nonzero pc");
    stall   = 1'b1;
    pc_next = 32'h1234_5678;
    rst_n   = 1'b0;
    @(negedge clk);
    chk(RESET_VECTOR, "reset while stalled");
    rst_n = 1'b1;
 
    stall = 1'b0;
    cycle(32'h0000_3000, 1'b0, 32'h0000_3000, "pre-async-reset");
    #2 rst_n = 1'b0;         // drop reset between edges
    #1;
    chk(RESET_VECTOR, "async reset (no clock edge yet)");
    @(negedge clk);
    rst_n = 1'b1;
 
    track = pc;
    for (i = 0; i < 2000; i++) begin
      logic [31:0] nxt;
      logic        st;
      nxt = $urandom;
      st  = ($urandom_range(0, 3) == 0);   // stall ~25% of cycles
      if (!st) track = nxt;
      cycle(nxt, st, track, "random");
    end
 
    $display("\n program_counter_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end
 
endmodule
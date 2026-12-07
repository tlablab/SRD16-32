`timescale 1ns/1ps

module fetch_unit_tb;

  localparam logic [1:0] SEL_SEQ    = 2'b00;
  localparam logic [1:0] SEL_BRANCH = 2'b01;
  localparam logic [1:0] SEL_JALR   = 2'b10;

  logic        clk, rst_n, stall;
  logic [1:0]  pc_sel;
  logic [31:0] branch_target, jalr_target;
  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] instr, pc, pc_plus4;

  integer errors = 0, tests = 0;

  fetch_unit dut (
    .clk(clk), .rst_n(rst_n), .stall(stall),
    .pc_sel(pc_sel),
    .branch_target(branch_target), .jalr_target(jalr_target),
    .imem_addr(imem_addr), .imem_rdata(imem_rdata),
    .instr(instr), .pc(pc), .pc_plus4(pc_plus4)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  logic [31:0] mem [0:1023];
  assign imem_rdata = mem[imem_addr[11:2]];

  function automatic logic [31:0] exp_instr(input logic [31:0] a);
    return 32'hC0DE_0000 + {22'b0, a[11:2]};
  endfunction

  logic [31:0] exp_pc;

  task automatic step(input logic [1:0] sel, input logic [31:0] b_tgt, j_tgt,
                      input logic st, input string tag);
    pc_sel = sel; branch_target = b_tgt; jalr_target = j_tgt; stall = st;
    #1;

    tests++;
    if (pc !== exp_pc) begin
      errors++;
      $display("FAIL %-26s pc=%h exp=%h", tag, pc, exp_pc);
    end
    if (imem_addr !== pc) begin
      errors++;
      $display("FAIL %-26s imem_addr=%h but pc=%h", tag, imem_addr, pc);
    end
    if (pc_plus4 !== (pc + 32'd4)) begin
      errors++;
      $display("FAIL %-26s pc_plus4=%h exp=%h", tag, pc_plus4, pc + 32'd4);
    end
    if (instr !== exp_instr(pc)) begin
      errors++;
      $display("FAIL %-26s instr=%h exp=%h (pc=%h)", tag, instr, exp_instr(pc), pc);
    end

    if (!st) begin
      case (sel)
        SEL_BRANCH: exp_pc = b_tgt;
        SEL_JALR:   exp_pc = j_tgt;
        default:    exp_pc = exp_pc + 32'd4;
      endcase
    end

    @(negedge clk);
  endtask

  task automatic seq(input string tag);
    step(SEL_SEQ, 32'h0, 32'h0, 1'b0, tag);
  endtask
  task automatic hold(input string tag);
    step(SEL_SEQ, 32'h0, 32'h0, 1'b1, tag);
  endtask
  task automatic branch(input logic [31:0] t, input string tag);
    step(SEL_BRANCH, t, 32'h0, 1'b0, tag);
  endtask
  task automatic jump(input logic [31:0] t, input string tag);
    step(SEL_JALR, 32'h0, t, 1'b0, tag);
  endtask

  integer i, k;
  logic [31:0] held_pc;

  initial begin
    for (i = 0; i < 1024; i++) mem[i] = 32'hC0DE_0000 + i;
    pc_sel = SEL_SEQ; branch_target = 0; jalr_target = 0; stall = 0;

    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    rst_n  = 1'b1;
    exp_pc = 32'h0000_0000;
    #1;
    tests++;
    if (pc !== 32'h0 || imem_addr !== 32'h0) begin
      errors++;
      $display("FAIL reset: pc=%h imem_addr=%h (both should be 0)", pc, imem_addr);
    end
    if (instr !== exp_instr(32'h0)) begin
      errors++;
      $display("FAIL reset: instr=%h exp=%h", instr, exp_instr(32'h0));
    end

    for (i = 0; i < 12; i++) seq($sformatf("seq %0d", i));

    held_pc = exp_pc;
    for (i = 0; i < 5; i++) hold($sformatf("stall %0d", i));
    tests++;
    if (exp_pc !== held_pc) begin
      errors++;
      $display("FAIL model desync during stall");
    end
    seq("resume after stall");
    seq("seq after resume");

    branch(32'h0000_0200, "branch forward");
    seq("seq after fwd branch");
    branch(32'h0000_0010, "branch backward");
    seq("seq after back branch");
    branch(pc,            "branch to self");
    seq("escape self-branch");

    jump(32'h0000_0400, "jalr -> 0x400");
    seq("seq after jalr");
    jump(32'h0000_0008, "jalr -> 0x008");
    seq("seq after jalr 2");

    held_pc = exp_pc;
    step(SEL_BRANCH, 32'h0000_0300, 32'h0,          1'b1, "stalled branch");
    step(SEL_JALR,   32'h0,         32'h0000_0900,  1'b1, "stalled jalr");
    tests++;
    if (exp_pc !== held_pc) begin
      errors++;
      $display("FAIL model desync: stall should have blocked the redirect");
    end
    seq("resume after stalled redirect");

    jump(32'h0000_0100, "enter loop at 0x100");
    for (k = 0; k < 3; k++) begin
      seq($sformatf("loop%0d body 0", k));
      seq($sformatf("loop%0d body 1", k));
      seq($sformatf("loop%0d body 2", k));
      branch(32'h0000_0100, $sformatf("loop%0d back-edge", k));
    end
    seq("fall through loop exit");

    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n  = 1'b1;
    exp_pc = 32'h0000_0000;
    seq("first fetch after reset");
    seq("second fetch after reset");

    for (i = 0; i < 3000; i++) begin
      logic [1:0]  s;
      logic [31:0] bt, jt;
      logic        st;
      s  = $urandom_range(0, 2);
      bt = {$urandom} & 32'h0000_0FFC;
      jt = {$urandom} & 32'h0000_0FFC;
      st = ($urandom_range(0, 4) == 0);
      step(s, bt, jt, st, "random");
    end

    $display("\n fetch_unit_tb: %0d cycles checked, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end

  initial begin
    #5_000_000;
    $display("[%0t] GLOBAL TIMEOUT", $time);
    $stop;
  end

endmodule
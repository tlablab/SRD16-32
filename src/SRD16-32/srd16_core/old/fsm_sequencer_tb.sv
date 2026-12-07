// ============================================================================
//  fsm_sequencer_tb.sv  -  multi-cycle control FSM
//
//      module fsm_sequencer (
//          input  logic clk, rst_n,
//          input  logic dec_mem_read, dec_mem_write, is_muldiv,
//          input  logic alu_busy, lsu_stall,
//          output logic pc_stall, alu_start, mem_en, wb_en );
//
//  Drives the status inputs the way the datapath will and checks BOTH the
//  state sequence and the control outputs, cycle by cycle.
//
//  Why check the state and not just the outputs: S_FETCH and S_EXECUTE emit
//  identical control (all defaults), so the outputs alone cannot tell them
//  apart. The TB reads dut.state hierarchically -- normal for a testbench,
//  and it means a wrong transition is caught at the cycle it happens rather
//  than several cycles later when a count comes out wrong.
//
//  >>> Assumes the enum declaration order in fsm_sequencer is:
//        S_FETCH, S_DECODE, S_EXECUTE, S_MEM, S_WB   (i.e. 0..4)
//      If you reorder it, update the ST_* localparams below.
//
//      vlog -sv fsm_sequencer.sv fsm_sequencer_tb.sv
//      vsim fsm_sequencer_tb       (then: run -all)
// ============================================================================
`timescale 1ns/1ps

module fsm_sequencer_tb;

  localparam logic [2:0] ST_FETCH   = 3'd0;
  localparam logic [2:0] ST_DECODE  = 3'd1;
  localparam logic [2:0] ST_EXECUTE = 3'd2;
  localparam logic [2:0] ST_MEM     = 3'd3;
  localparam logic [2:0] ST_WB      = 3'd4;

  logic clk, rst_n;
  logic dec_mem_read, dec_mem_write, is_muldiv, alu_busy, lsu_stall;
  logic pc_stall, alu_start, mem_en, wb_en;

  integer errors = 0, tests = 0;
  integer cycle_count = 0;          // cycles used by the instruction in flight

  fsm_sequencer dut (
    .clk(clk), .rst_n(rst_n),
    .dec_mem_read(dec_mem_read), .dec_mem_write(dec_mem_write),
    .is_muldiv(is_muldiv), .alu_busy(alu_busy), .lsu_stall(lsu_stall),
    .pc_stall(pc_stall), .alu_start(alu_start),
    .mem_en(mem_en), .wb_en(wb_en)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function automatic string st_name(input logic [2:0] s);
    case (s)
      ST_FETCH:   return "FETCH  ";
      ST_DECODE:  return "DECODE ";
      ST_EXECUTE: return "EXECUTE";
      ST_MEM:     return "MEM    ";
      ST_WB:      return "WB     ";
      default:    return "ILLEGAL";
    endcase
  endfunction

  // ------------------------------------------------------------------
  //  check the current cycle, then advance
  //  (called from a negedge; inputs are set by the caller beforehand)
  // ------------------------------------------------------------------
  task automatic cyc(input logic [2:0] exp_state,
                     input logic e_pc_stall, e_alu_start, e_mem_en, e_wb_en,
                     input string tag);
    #1;
    tests++;
    if (dut.state !== exp_state) begin
      errors++;
      $display("FAIL %-28s state    got %s exp %s",
               tag, st_name(dut.state), st_name(exp_state));
    end
    if (pc_stall !== e_pc_stall) begin
      errors++;
      $display("FAIL %-28s pc_stall got %b exp %b", tag, pc_stall, e_pc_stall);
    end
    if (alu_start !== e_alu_start) begin
      errors++;
      $display("FAIL %-28s alu_start got %b exp %b", tag, alu_start, e_alu_start);
    end
    if (mem_en !== e_mem_en) begin
      errors++;
      $display("FAIL %-28s mem_en   got %b exp %b", tag, mem_en, e_mem_en);
    end
    if (wb_en !== e_wb_en) begin
      errors++;
      $display("FAIL %-28s wb_en    got %b exp %b", tag, wb_en, e_wb_en);
    end
    cycle_count++;
    @(negedge clk);
  endtask

  // ------------------------------------------------------------------
  //  invariant monitor -- runs for the whole simulation
  // ------------------------------------------------------------------
  always @(negedge clk) begin
    if (rst_n) begin
      // the PC may only advance during writeback
      if (!pc_stall && !wb_en) begin
        errors++;
        $display("FAIL [%0t] PC released outside writeback (state=%s)",
                 $time, st_name(dut.state));
      end
      // never a memory cycle and a writeback cycle at once
      if (mem_en && wb_en) begin
        errors++;
        $display("FAIL [%0t] mem_en and wb_en asserted together", $time);
      end
      // start may only fire for a mul/div instruction
      if (alu_start && !is_muldiv) begin
        errors++;
        $display("FAIL [%0t] alu_start asserted for a non-mul/div op", $time);
      end
    end
  end

  // ------------------------------------------------------------------
  //  one instruction per class
  // ------------------------------------------------------------------
  task automatic run_alu_op(input string tag);
    cycle_count = 0;
    dec_mem_read = 1'b0; dec_mem_write = 1'b0; is_muldiv = 1'b0;
    alu_busy = 1'b0; lsu_stall = 1'b0;
    cyc(ST_FETCH,   1'b1,1'b0,1'b0,1'b0, $sformatf("%s FETCH",   tag));
    cyc(ST_DECODE,  1'b1,1'b0,1'b0,1'b0, $sformatf("%s DECODE",  tag));
    cyc(ST_EXECUTE, 1'b1,1'b0,1'b0,1'b0, $sformatf("%s EXECUTE", tag));
    cyc(ST_WB,      1'b0,1'b0,1'b0,1'b1, $sformatf("%s WB",      tag));
    chk_cycles(4, tag);
  endtask

  task automatic run_mem_op(input logic is_load, input string tag);
    cycle_count = 0;
    dec_mem_read = is_load; dec_mem_write = ~is_load; is_muldiv = 1'b0;
    alu_busy = 1'b0; lsu_stall = 1'b0;
    cyc(ST_FETCH,   1'b1,1'b0,1'b0,1'b0, $sformatf("%s FETCH",   tag));
    cyc(ST_DECODE,  1'b1,1'b0,1'b0,1'b0, $sformatf("%s DECODE",  tag));
    cyc(ST_EXECUTE, 1'b1,1'b0,1'b0,1'b0, $sformatf("%s EXECUTE", tag));
    cyc(ST_MEM,     1'b1,1'b0,1'b1,1'b0, $sformatf("%s MEM",     tag));
    cyc(ST_WB,      1'b0,1'b0,1'b0,1'b1, $sformatf("%s WB",      tag));
    chk_cycles(5, tag);
  endtask

  // busy_cycles = how many EXTRA cycles the mul/div unit holds busy
  task automatic run_muldiv(input int busy_cycles, input string tag);
    int i;
    cycle_count = 0;
    dec_mem_read = 1'b0; dec_mem_write = 1'b0; is_muldiv = 1'b1;
    alu_busy = 1'b0; lsu_stall = 1'b0;
    cyc(ST_FETCH,  1'b1,1'b0,1'b0,1'b0, $sformatf("%s FETCH",  tag));
    // alu_start must pulse here, and ONLY here
    cyc(ST_DECODE, 1'b1,1'b1,1'b0,1'b0, $sformatf("%s DECODE", tag));
    // the unit is running: hold in EXECUTE, start must have dropped
    alu_busy = 1'b1;
    for (i = 0; i < busy_cycles; i++)
      cyc(ST_EXECUTE, 1'b1,1'b0,1'b0,1'b0,
          $sformatf("%s EXEC busy %0d", tag, i));
    alu_busy = 1'b0;
    cyc(ST_EXECUTE, 1'b1,1'b0,1'b0,1'b0, $sformatf("%s EXEC done", tag));
    cyc(ST_WB,      1'b0,1'b0,1'b0,1'b1, $sformatf("%s WB",     tag));
    chk_cycles(4 + busy_cycles, tag);
  endtask

  // wait_cycles = how many EXTRA cycles memory holds lsu_stall
  task automatic run_load_waited(input int wait_cycles, input string tag);
    int i;
    cycle_count = 0;
    dec_mem_read = 1'b1; dec_mem_write = 1'b0; is_muldiv = 1'b0;
    alu_busy = 1'b0; lsu_stall = 1'b0;
    cyc(ST_FETCH,   1'b1,1'b0,1'b0,1'b0, $sformatf("%s FETCH",   tag));
    cyc(ST_DECODE,  1'b1,1'b0,1'b0,1'b0, $sformatf("%s DECODE",  tag));
    cyc(ST_EXECUTE, 1'b1,1'b0,1'b0,1'b0, $sformatf("%s EXECUTE", tag));
    lsu_stall = 1'b1;
    for (i = 0; i < wait_cycles; i++)
      // mem_en must STAY high while waiting: the request is held until
      // memory accepts it
      cyc(ST_MEM, 1'b1,1'b0,1'b1,1'b0, $sformatf("%s MEM wait %0d", tag, i));
    lsu_stall = 1'b0;
    cyc(ST_MEM, 1'b1,1'b0,1'b1,1'b0, $sformatf("%s MEM ready", tag));
    cyc(ST_WB,  1'b0,1'b0,1'b0,1'b1, $sformatf("%s WB",        tag));
    chk_cycles(5 + wait_cycles, tag);
  endtask

  task automatic chk_cycles(input int exp, input string tag);
    tests++;
    if (cycle_count != exp) begin
      errors++;
      $display("FAIL %-28s took %0d cycles, expected %0d", tag, cycle_count, exp);
    end
  endtask

  integer i;

  initial begin
    dec_mem_read = 1'b0; dec_mem_write = 1'b0; is_muldiv = 1'b0;
    alu_busy = 1'b0; lsu_stall = 1'b0;

    // ---- reset ----
    $display("---- reset -> S_FETCH ----");
    rst_n = 1'b0;
    repeat (3) @(negedge clk);
    #1;
    tests++;
    if (dut.state !== ST_FETCH) begin
      errors++;
      $display("FAIL reset: state = %s, expected FETCH", st_name(dut.state));
    end
    if (wb_en || mem_en || alu_start) begin
      errors++;
      $display("FAIL reset: control outputs not idle");
    end
    rst_n = 1'b1;
    // Do NOT wait for another negedge here. Reset has just been released and
    // the FSM is sitting in S_FETCH; letting a clock edge pass would consume
    // that first FETCH cycle and put every subsequent check one state ahead.

    // ---- one of each instruction class ----
    $display("---- ALU op (4 cycles) ----");
    run_alu_op("add");
    run_alu_op("xor");

    $display("---- load / store (5 cycles) ----");
    run_mem_op(1'b1, "lw");
    run_mem_op(1'b0, "sw");

    $display("---- branch / jump: no memory, no writeback stall ----");
    run_alu_op("beq");
    run_alu_op("jal");

    // ---- mul/div: EXECUTE extends, alu_start stays a single pulse ----
    $display("---- MUL (iterative unit, ~6 busy cycles) ----");
    run_muldiv(6, "mul");

    $display("---- DIV (~32 busy cycles) ----");
    run_muldiv(32, "div");

    $display("---- mul/div with zero busy cycles (edge case) ----");
    run_muldiv(0, "muldiv-fast");

    // ---- memory wait states ----
    $display("---- load with memory wait states ----");
    run_load_waited(1, "lw wait1");
    run_load_waited(3, "lw wait3");
    run_load_waited(0, "lw nowait");

    // ---- back to back, mixed ----
    $display("---- back-to-back mixed instruction stream ----");
    run_alu_op ("mix add");
    run_mem_op (1'b1, "mix lw");
    run_muldiv (6,    "mix mul");
    run_mem_op (1'b0, "mix sw");
    run_alu_op ("mix sub");
    run_muldiv (32,   "mix div");
    run_alu_op ("mix or");

    // ---- long hold: the FSM must not time out on its own ----
    $display("---- long mul/div hold (200 cycles) ----");
    run_muldiv(200, "long div");

    // ---- mid-instruction reset ----
    $display("---- reset mid-instruction ----");
    dec_mem_read = 1'b1; dec_mem_write = 1'b0; is_muldiv = 1'b0;
    alu_busy = 1'b0; lsu_stall = 1'b0;
    cyc(ST_FETCH,   1'b1,1'b0,1'b0,1'b0, "midrst FETCH");
    cyc(ST_DECODE,  1'b1,1'b0,1'b0,1'b0, "midrst DECODE");
    rst_n = 1'b0;
    @(negedge clk);
    #1;
    tests++;
    if (dut.state !== ST_FETCH) begin
      errors++;
      $display("FAIL mid-instruction reset: state = %s", st_name(dut.state));
    end
    rst_n = 1'b1;
    // same as above: start checking in the cycle reset is released
    run_alu_op("after reset");

    // ---- randomized instruction stream ----
    $display("---- randomized stream (300 instructions) ----");
    for (i = 0; i < 300; i++) begin
      case ($urandom_range(0, 3))
        0: run_alu_op("rand alu");
        1: run_mem_op($urandom_range(0,1), "rand mem");
        2: run_muldiv($urandom_range(0, 34), "rand muldiv");
        3: run_load_waited($urandom_range(0, 3), "rand lw wait");
      endcase
    end

    $display("\n==== fsm_sequencer_tb: %0d tests, %0d failures ====", tests, errors);
    if (errors == 0) $display("**** ALL TESTS PASSED ****");
    else             $display("**** %0d FAILURES ****", errors);
    $stop;
  end

  // safety net
  initial begin
    #10_000_000;
    $display("[%0t] GLOBAL TIMEOUT -- the FSM is probably stuck", $time);
    $stop;
  end

endmodule
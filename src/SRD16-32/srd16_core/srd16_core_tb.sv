`timescale 1ns/1ps

`define CORE  dut_core
`define REGS  `CORE.u_regfile.u_array.regs

module srd16_core_tb;

  localparam int    ADDR_BITS   = 13;
  localparam string HEX_FILE    = "r0.hex";
  localparam string DMEM_INIT   = HEX_FILE;
  localparam logic [31:0] HALT_ADDR = 32'h0000_1ffc;
  localparam int    MAX_INSTR   = 100000;
  localparam int    MAX_TRACE   = 2000;
  localparam int    STALL_LIMIT = 5000;
  localparam int    WORDS       = 1 << (ADDR_BITS - 2);

  logic clk, rst_n;

  logic [31:0] imem_addr, imem_rdata;
  logic        imem_re;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic        dmem_we, dmem_req, dmem_ready;

  integer instr_count = 0;
  integer cycle_count = 0;
  integer trace_lines = 0;
  integer fd_dump, fd_trace;
  bit     halted  = 1'b0;
  bit     timeout = 1'b0;
  string  halt_kind = "none";
  logic [31:0] halt_code = 32'h0;

  srd16_core dut_core (
    .clk(clk), .rst_n(rst_n),
    .imem_addr(imem_addr), .imem_re(imem_re), .imem_rdata(imem_rdata),
    .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
    .dmem_we(dmem_we),     .dmem_req(dmem_req),
    .dmem_rdata(dmem_rdata), .dmem_ready(dmem_ready)
  );

  imem #(.ADDR_BITS(ADDR_BITS), .INIT_FILE(HEX_FILE)) u_imem (
    .clk(clk), .re(imem_re), .addr(imem_addr), .rdata(imem_rdata)
  );

  dmem #(.ADDR_BITS(ADDR_BITS), .INIT_FILE(DMEM_INIT)) u_dmem (
    .clk(clk), .addr(dmem_addr), .wdata(dmem_wdata),
    .we(dmem_we), .rdata(dmem_rdata)
  );

  assign dmem_ready = 1'b1;

  initial clk = 1'b0;
  always #5 clk = ~clk;

  always @(posedge clk) if (rst_n) cycle_count++;

  logic [31:0] shadow [0:15];

  always @(posedge clk) begin
    if (rst_n && `CORE.wb_ctrl.reg_write && (`CORE.wb_rd != 4'd0))
      shadow[`CORE.wb_rd] <= `CORE.wb_data;
  end

  bit touched [0:WORDS-1];

  always @(posedge clk) begin
    if (rst_n && dmem_we)
      touched[dmem_addr[ADDR_BITS-1:2]] = 1'b1;
  end
  
  initial begin
    @(posedge rst_n);            // wait for reset release
    $display("");
    $display("cyc | EX: alu_res  start op | MEM: alu_res  fwd_data | WB: sel rw rd  alu_res   pc4       data     | rf_we");
    $display("----+-----------------------+------------------------+---------------------------------------------+------");
    repeat (60) begin
        @(posedge clk);
        #1;                      // settle past the edge
        $display("%3d | %h  %b  %h | %h  %h | %b  %b  %2d %h %h %h | %b",
            cycle_count,
            `CORE.ex_alu_res,
            `CORE.ex_alu_start,
            `CORE.ex_ctrl.alu_op,
            `CORE.mem_alu_res,
            `CORE.mem_fwd_data,
            `CORE.wb_ctrl.wb_sel,
            `CORE.wb_ctrl.reg_write,
            `CORE.wb_rd,
            `CORE.wb_alu_res,
            `CORE.wb_pc4,
            `CORE.wb_data,
            `CORE.u_regfile.we
        );
    end
    $display("");
  end
  
  initial begin
     @(posedge rst_n);
     repeat (60) begin
         @(posedge clk); #1;
         $display("%3d | a=%h b=%h sub=%b | sum=%h | logic=%h shift=%h lt=%b | muldiv=%h",
             cycle_count,
             `CORE.u_alu.a, `CORE.u_alu.b, `CORE.u_alu.u_addsub.sub,
             `CORE.u_alu.sum,
             `CORE.u_alu.logic_y, `CORE.u_alu.shift_y, `CORE.u_alu.lt,
             `CORE.u_alu.muldiv_result);
     end
  end

  function automatic logic [31:0] instr_at(input logic [31:0] pc);
    return u_imem.mem[pc[ADDR_BITS-1:2]];
  endfunction

  task automatic log_retire(input logic [31:0] pc, instr,
                            input logic wrote, input logic [3:0] rd,
                            input logic [31:0] val);
    instr_count++;
    if (wrote) $fwrite(fd_trace, "%h %h r%0d=%h\n", pc, instr, rd, val);
    else       $fwrite(fd_trace, "%h %h -\n", pc, instr);

    if (trace_lines < MAX_TRACE) begin
      if (wrote) $display("  %h  %h   r%0d <- %h", pc, instr, rd, val);
      else       $display("  %h  %h", pc, instr);
      trace_lines++;
      if (trace_lines == MAX_TRACE)
        $display("  ... console trace capped, full trace in rtl_trace.txt");
    end
  endtask

  task automatic dump_state();
    int i, changed;

    fd_dump = $fopen("rtl_dump.txt", "w");
    $fwrite(fd_dump, "# SRD-16 RTL final state\n");
    $fwrite(fd_dump, "halt %s %h\n", halt_kind, halt_code);
    $fwrite(fd_dump, "steps %0d\n", instr_count);
    $fwrite(fd_dump, "cycles %0d\n", cycle_count);

    $display("");
    $display("================ REGISTERS ================");
    for (i = 0; i < 16; i++) begin
      $display("  r%0d%s= %h", i, (i < 10) ? "  " : " ", `REGS[i]);
      $fwrite(fd_dump, "reg %0d %h\n", i, `REGS[i]);
    end

    for (i = 1; i < 16; i++) begin
      if (`REGS[i] !== shadow[i]) begin
        $display("  ** MISMATCH r%0d: array=%h shadow=%h  (register file bug)",
                 i, `REGS[i], shadow[i]);
        $fwrite(fd_dump, "# MISMATCH reg %0d array %h shadow %h\n",
                i, `REGS[i], shadow[i]);
      end
    end
    if (`REGS[0] !== 32'h0) begin
      $display("  ** r0 IS NOT ZERO: %h", `REGS[0]);
      $fwrite(fd_dump, "# r0 not zero: %h\n", `REGS[0]);
    end

    $display("");
    $display("============ DATA MEMORY (changed) ============");
    changed = 0;
    for (i = 0; i < WORDS; i++) begin
      if (touched[i]) begin
        $display("  %8h = %h", i * 4, u_dmem.mem[i]);
        $fwrite(fd_dump, "mem %h %h\n", i * 4, u_dmem.mem[i]);
        changed++;
      end
    end
    if (changed == 0) $display("  (no data memory writes)");

    $fclose(fd_dump);

    $display("");
    $display("=================== SUMMARY ===================");
    $display("  halt reason          : %s (code %h)", halt_kind, halt_code);
    $display("  instructions retired : %0d", instr_count);
    $display("  clock cycles         : %0d", cycle_count);
    if (instr_count > 0)
      $display("  cycles per instruction: %0d.%02d",
               cycle_count / instr_count,
               ((cycle_count * 100) / instr_count) % 100);
    $display("  memory words changed : %0d", changed);
    $display("  wrote rtl_dump.txt and rtl_trace.txt");
    $display("===============================================");
  endtask

  logic [31:0] retire_pc, retire_instr;
  logic [31:0] last_pc;
  bit          have_last = 1'b0;
  logic        wrote;
  int          idle;

  initial begin
    for (int i = 0; i < 16;    i++) shadow[i]  = 32'h0;
    for (int i = 0; i < WORDS; i++) touched[i] = 1'b0;

    fd_trace = $fopen("rtl_trace.txt", "w");
    $fwrite(fd_trace, "# pc       instr     write\n");

    rst_n = 1'b0;
    repeat (4) @(negedge clk);
    rst_n = 1'b1;

    $display("---- running %s  (halt on SW to %h) ----", HEX_FILE, HALT_ADDR);

    idle = 0;

    forever begin
      @(negedge clk);
      if (!rst_n) continue;

      if (`CORE.wb_ctrl != '0) begin
        idle         = 0;
        retire_pc    = `CORE.wb_pc4 - 32'd4;
        retire_instr = instr_at(retire_pc);
        wrote        = `CORE.wb_ctrl.reg_write && (`CORE.wb_rd != 4'd0);
        log_retire(retire_pc, retire_instr, wrote, `CORE.wb_rd, `CORE.wb_data);

        if (have_last && (retire_pc == last_pc)) begin
          halted    = 1'b1;
          halt_kind = "selfbranch";
          $display("");
          $display("---- halted: self-branch at pc %h after %0d instructions ----",
                   retire_pc, instr_count);
          break;
        end
        last_pc   = retire_pc;
        have_last = 1'b1;

        if (instr_count >= MAX_INSTR) begin
          $display("");
          $display("*** RAN AWAY: %0d instructions without halting.", MAX_INSTR);
          $display("    Expected a store to %h or a self-branch.", HALT_ADDR);
          timeout   = 1'b1;
          halt_kind = "runaway";
          break;
        end
      end
      else begin
        idle++;
        if (idle > STALL_LIMIT) begin
          $display("");
          $display("*** STUCK: no instruction retired for %0d cycles.", STALL_LIMIT);
          $display("    Most likely alu_busy or lsu_stall is stuck high.");
          timeout   = 1'b1;
          halt_kind = "stuck";
          break;
        end
      end

      if (dmem_we && (dmem_addr == HALT_ADDR)) begin
        retire_pc    = `CORE.mem_pc4 - 32'd4;
        retire_instr = instr_at(retire_pc);
        halt_code    = dmem_wdata;
        log_retire(retire_pc, retire_instr, 1'b0, 4'd0, 32'h0);  // SW writes no rd
        halted    = 1'b1;
        halt_kind = "mmio";
        $display("");
        $display("---- halted: SW to %h, code %h, after %0d instructions ----",
                 HALT_ADDR, halt_code, instr_count);
        @(negedge clk);
        break;
      end
    end

    $fclose(fd_trace);
    dump_state();

    if (halted) $display("\n**** PROGRAM COMPLETED -- diff rtl_dump.txt against the model ****");
    else        $display("\n**** DID NOT COMPLETE ****");

    $stop;
  end

endmodule
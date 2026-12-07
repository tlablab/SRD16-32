`timescale 1ns/1ps

module load_store_unit_tb;

  logic [31:0] addr, wdata;
  logic        mem_read, mem_write;
  logic [31:0] dmem_addr, dmem_wdata;
  logic        dmem_we, dmem_req;
  logic [31:0] dmem_rdata;
  logic        dmem_ready;
  logic [31:0] load_data;
  logic        misaligned;
  logic        stall;

  integer errors = 0, tests = 0;

  load_store_unit dut (
    .addr(addr), .wdata(wdata),
    .mem_read(mem_read), .mem_write(mem_write),
    .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
    .dmem_we(dmem_we), .dmem_req(dmem_req),
    .dmem_rdata(dmem_rdata), .dmem_ready(dmem_ready),
    .load_data(load_data), .misaligned(misaligned), .stall(stall)
  );

  task automatic chk(input string tag,
                     input logic [31:0] a, d,
                     input logic mr, mw,
                     input logic [31:0] rdata, input logic ready);
    logic exp_req, exp_we, exp_stall, exp_mis;

    addr = a; wdata = d;
    mem_read = mr; mem_write = mw;
    dmem_rdata = rdata; dmem_ready = ready;
    #1;

    exp_req   = mr | mw;
    exp_we    = mw;
    exp_stall = (mr | mw) & ~ready;
    exp_mis   = (a[1:0] != 2'b00);

    tests++;
    if (dmem_addr  !== a)         begin errors++;
      $display("FAIL %-30s dmem_addr  got %h exp %h", tag, dmem_addr, a); end
    if (dmem_wdata !== d)         begin errors++;
      $display("FAIL %-30s dmem_wdata got %h exp %h", tag, dmem_wdata, d); end
    if (dmem_we    !== exp_we)    begin errors++;
      $display("FAIL %-30s dmem_we    got %b exp %b", tag, dmem_we, exp_we); end
    if (dmem_req   !== exp_req)   begin errors++;
      $display("FAIL %-30s dmem_req   got %b exp %b", tag, dmem_req, exp_req); end
    if (load_data  !== rdata)     begin errors++;
      $display("FAIL %-30s load_data  got %h exp %h", tag, load_data, rdata); end
    if (stall      !== exp_stall) begin errors++;
      $display("FAIL %-30s stall      got %b exp %b (mr=%b mw=%b ready=%b)",
               tag, stall, exp_stall, mr, mw, ready); end
    if (exp_req && (misaligned !== exp_mis)) begin errors++;
      $display("FAIL %-30s misaligned got %b exp %b (addr=%h)",
               tag, misaligned, exp_mis, a); end
  endtask

  task automatic ld(input logic [31:0] a, rdata, input logic ready,
                    input string tag);
    chk(tag, a, 32'hBAD0_BAD0, 1'b1, 1'b0, rdata, ready);   // wdata = garbage
  endtask
  task automatic st(input logic [31:0] a, d, input logic ready,
                    input string tag);
    chk(tag, a, d, 1'b0, 1'b1, 32'hDEAD_0000, ready);
  endtask
  task automatic none(input logic [31:0] a, input logic ready,
                      input string tag);
    chk(tag, a, 32'hBAD0_BAD0, 1'b0, 1'b0, 32'hDEAD_0000, ready);
  endtask

  integer i;
  logic [31:0] ra, rd, rw;

  initial begin

    ld(32'h0000_0000, 32'h1111_1111, 1'b1, "addr 0");
    ld(32'h0000_1000, 32'h1111_1111, 1'b1, "addr 0x1000");
    ld(32'hFFFF_FFFC, 32'h1111_1111, 1'b1, "addr near top");
    ld(32'h8000_0000, 32'h1111_1111, 1'b1, "addr sign bit set");
    ld(32'hAAAA_AAA8, 32'h1111_1111, 1'b1, "addr alternating bits");
    st(32'h0000_2000, 32'h2222_2222, 1'b1, "store addr passthrough");

    ld(32'h0000_1000, 32'h0, 1'b1, "...00 aligned");
    ld(32'h0000_1001, 32'h0, 1'b1, "...01 misaligned");
    ld(32'h0000_1002, 32'h0, 1'b1, "...10 misaligned");
    ld(32'h0000_1003, 32'h0, 1'b1, "...11 misaligned");
    ld(32'h0000_1004, 32'h0, 1'b1, "...00 aligned again");
    st(32'hFFFF_FFFF, 32'h0, 1'b1, "top address, misaligned");
    st(32'hFFFF_FFFC, 32'h0, 1'b1, "top address, aligned");

    chk("no access (00)",       32'h1000, 32'hAA, 1'b0, 1'b0, 32'h55, 1'b1);
    chk("load      (10)",       32'h1000, 32'hAA, 1'b1, 1'b0, 32'h55, 1'b1);
    chk("store     (01)",       32'h1000, 32'hAA, 1'b0, 1'b1, 32'h55, 1'b1);
    chk("both (11, unreachable)", 32'h1000, 32'hAA, 1'b1, 1'b1, 32'h55, 1'b1);

    ld(32'h0000_3000, 32'hFEED_FACE, 1'b1, "load, wdata = garbage");

    st(32'h0000_4000, 32'h0000_0000, 1'b1, "store 0");
    st(32'h0000_4000, 32'hFFFF_FFFF, 1'b1, "store -1");
    st(32'h0000_4000, 32'hDEAD_BEEF, 1'b1, "store DEADBEEF");
    st(32'h0000_4000, 32'h8000_0000, 1'b1, "store sign bit");

    ld(32'h0000_5000, 32'h0000_0000, 1'b1, "load 0");
    ld(32'h0000_5000, 32'hFFFF_FFFF, 1'b1, "load -1");
    ld(32'h0000_5000, 32'hCAFE_F00D, 1'b1, "load CAFEF00D");

    ld(32'h0000_6000, 32'h1111_1111, 1'b1, "load,  ready=1 -> no stall");
    ld(32'h0000_6000, 32'h1111_1111, 1'b0, "load,  ready=0 -> STALL");
    st(32'h0000_6000, 32'h2222_2222, 1'b1, "store, ready=1 -> no stall");
    st(32'h0000_6000, 32'h2222_2222, 1'b0, "store, ready=0 -> STALL");

    none(32'h0000_6000, 1'b1, "no access, ready=1 -> no stall");
    none(32'h0000_6000, 1'b0, "no access, ready=0 -> no stall");
    none(32'h0000_0000, 1'b0, "no access, addr 0,   ready=0");
    none(32'hFFFF_FFFF, 1'b0, "no access, odd addr, ready=0");
    none(32'h1234_5678, 1'b0, "no access, arbitrary addr");

    st  (32'h0000_9000, 32'hAAAA_AAAA, 1'b1, "store");
    ld  (32'h0000_9000, 32'hBBBB_BBBB, 1'b1, "then load (we must drop)");
    none(32'h0000_9000,                1'b1, "then idle (req must drop)");
    st  (32'h0000_9000, 32'hAAAA_AAAA, 1'b1, "store repeat");
    ld  (32'h0000_9000, 32'hBBBB_BBBB, 1'b0, "load, ready low");
    none(32'h0000_9000,                1'b0, "idle, ready low (no stall)");

    for (i = 0; i < 4000; i++) begin
      ra = $urandom;
      rw = $urandom;
      rd = $urandom;
      case ($urandom_range(0, 2))
        0: chk("rand idle",  ra, rw, 1'b0, 1'b0, rd, $urandom_range(0,1));
        1: chk("rand load",  ra, rw, 1'b1, 1'b0, rd, $urandom_range(0,1));
        2: chk("rand store", ra, rw, 1'b0, 1'b1, rd, $urandom_range(0,1));
      endcase
    end

    $display("\n load_store_unit_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end

endmodule
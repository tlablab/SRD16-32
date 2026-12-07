`timescale 1ns/1ps

module regfile_array_tb;

  logic        clk, rst_n;
  logic [3:0]  raddr1, raddr2, waddr;
  logic [31:0] wdata;
  logic        we;
  logic [31:0] wf_rdata1, wf_rdata2;
  logic [31:0] rf_rdata1, rf_rdata2;

  integer errors = 0, tests = 0;

  regfile_array #(.WRITE_FIRST(1'b1)) dut_wf (
    .clk(clk), .rst_n(rst_n),
    .raddr1(raddr1), .raddr2(raddr2), .waddr(waddr),
    .wdata(wdata), .we(we), .rdata1(wf_rdata1), .rdata2(wf_rdata2)
  );

  regfile_array #(.WRITE_FIRST(1'b0)) dut_rf (
    .clk(clk), .rst_n(rst_n),
    .raddr1(raddr1), .raddr2(raddr2), .waddr(waddr),
    .wdata(wdata), .we(we), .rdata1(rf_rdata1), .rdata2(rf_rdata2)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  logic [31:0] shadow [0:15];

  task automatic wr(input logic [3:0] a, input logic [31:0] d);
    @(negedge clk);
    waddr = a; wdata = d; we = 1'b1;
    @(negedge clk);
    we = 1'b0;
    shadow[a] = d;
  endtask

  task automatic chk_both(input logic [3:0] a1, a2, input string tag);
    raddr1 = a1; raddr2 = a2;
    #1;
    tests++;
    if (wf_rdata1 !== shadow[a1] || wf_rdata2 !== shadow[a2]) begin
      errors++;
      $display("FAIL %-26s WF p1[r%0d]=%h(exp %h) p2[r%0d]=%h(exp %h)",
               tag, a1, wf_rdata1, shadow[a1], a2, wf_rdata2, shadow[a2]);
    end
    if (rf_rdata1 !== shadow[a1] || rf_rdata2 !== shadow[a2]) begin
      errors++;
      $display("FAIL %-26s RF p1[r%0d]=%h(exp %h) p2[r%0d]=%h(exp %h)",
               tag, a1, rf_rdata1, shadow[a1], a2, rf_rdata2, shadow[a2]);
    end
  endtask

  integer i;

  initial begin
    we = 0; waddr = 0; wdata = 0; raddr1 = 0; raddr2 = 0;

    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    for (i = 0; i < 16; i++) shadow[i] = 32'b0;
    for (i = 0; i < 16; i++) chk_both(i[3:0], i[3:0], "post-reset");

    for (i = 0; i < 16; i++) wr(i[3:0], 32'hA5A5_0000 + i);
    for (i = 0; i < 16; i++) chk_both(i[3:0], i[3:0], "readback");

    raddr1 = 4'd3; raddr2 = 4'd12; #1;
    tests++;
    if (wf_rdata1 !== shadow[3] || wf_rdata2 !== shadow[12]) begin
      errors++;
      $display("FAIL dual-port  p1=%h(exp %h) p2=%h(exp %h)",
               wf_rdata1, shadow[3], wf_rdata2, shadow[12]);
    end

    wr(4'd7, 32'hDEAD_BEEF);
    chk_both(4'd7, 4'd6, "overwrite + neighbour lo");
    chk_both(4'd8, 4'd7, "neighbour hi");

    @(negedge clk);
    waddr = 4'd5; wdata = 32'h1234_5678; we = 1'b0;
    @(negedge clk);
    chk_both(4'd5, 4'd5, "we-low noop");

    @(negedge clk);
    waddr = 4'd9; wdata = 32'hCAFE_F00D; we = 1'b1;
    raddr1 = 4'd9; raddr2 = 4'd9;
    #1;
    tests++;
    if (wf_rdata1 !== 32'hCAFE_F00D || wf_rdata2 !== 32'hCAFE_F00D) begin
      errors++;
      $display("FAIL bypass WF=1: p1=%h p2=%h, expected the incoming CAFEF00D",
               wf_rdata1, wf_rdata2);
    end
    if (rf_rdata1 !== shadow[9] || rf_rdata2 !== shadow[9]) begin
      errors++;
      $display("FAIL bypass WF=0: p1=%h p2=%h, expected the stored %h",
               rf_rdata1, rf_rdata2, shadow[9]);
    end
    @(negedge clk);
    we = 1'b0; shadow[9] = 32'hCAFE_F00D;
    chk_both(4'd9, 4'd9, "after the write commits");

    @(negedge clk);
    waddr = 4'd10; wdata = 32'h0000_9999; we = 1'b1;
    raddr1 = 4'd11; raddr2 = 4'd11;
    #1;
    tests++;
    if (wf_rdata1 !== shadow[11] || rf_rdata1 !== shadow[11]) begin
      errors++;
      $display("FAIL false bypass: WF=%h RF=%h exp %h",
               wf_rdata1, rf_rdata1, shadow[11]);
    end
    @(negedge clk);
    we = 1'b0; shadow[10] = 32'h0000_9999;

    for (i = 0; i < 500; i++) begin
      logic [3:0] a;
      a = $urandom_range(0, 15);
      wr(a, $urandom);
      chk_both($urandom_range(0,15), $urandom_range(0,15), "random");
    end

    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
    for (i = 0; i < 16; i++) shadow[i] = 32'b0;
    for (i = 0; i < 16; i++) chk_both(i[3:0], i[3:0], "post-reset2");

    $display("\n regfile_array_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end

endmodule
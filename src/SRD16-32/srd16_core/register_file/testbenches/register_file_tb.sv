`timescale 1ns/1ps

module register_file_tb;

  logic        clk, rst_n;
  logic [3:0]  raddr1, raddr2, waddr;
  logic        we;
  logic [31:0] wdata;
  logic [31:0] rdata1, rdata2;

  integer errors = 0, tests = 0;

  register_file dut (
    .clk(clk), .rst_n(rst_n),
    .raddr1(raddr1), .raddr2(raddr2),
    .rdata1(rdata1), .rdata2(rdata2),
    .waddr(waddr), .we(we), .wdata(wdata)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  logic [31:0] ref_reg [0:15];

  task automatic wr(input logic [3:0] a, input logic [31:0] d);
    @(negedge clk);
    waddr = a; wdata = d; we = 1'b1;
    @(negedge clk);
    we = 1'b0;
    if (a != 4'd0) ref_reg[a] = d;
  endtask

  task automatic chk(input logic [3:0] a1, a2, input string tag);
    raddr1 = a1; raddr2 = a2;
    #1;
    tests++;
    if (rdata1 !== ref_reg[a1] || rdata2 !== ref_reg[a2]) begin
      errors++;
      $display("FAIL %-26s p1[r%0d]=%h(exp %h) p2[r%0d]=%h(exp %h)",
               tag, a1, rdata1, ref_reg[a1], a2, rdata2, ref_reg[a2]);
    end
  endtask

  integer i;

  initial begin
    we = 0; waddr = 0; wdata = 0; raddr1 = 0; raddr2 = 0;
    for (i = 0; i < 16; i++) ref_reg[i] = 32'b0;

    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
    for (i = 0; i < 16; i++) chk(i[3:0], i[3:0], "post-reset");

    for (i = 1; i < 16; i++) wr(i[3:0], 32'h1111_0000 + i);
    for (i = 0; i < 16; i++) chk(i[3:0], i[3:0], "readback");

    chk(4'd3, 4'd12, "dual-port");
    chk(4'd15, 4'd1, "dual-port reversed");

    wr(4'd0, 32'hFFFF_FFFF);
    chk(4'd0, 4'd0, "r0 after write of all ones");
    wr(4'd0, 32'h1234_5678);
    chk(4'd0, 4'd7, "r0 after second write");
    raddr1 = 4'd0; raddr2 = 4'd9; #1;
    tests++;
    if (rdata1 !== 32'b0) begin
      errors++;
      $display("FAIL r0 read nonzero: %h", rdata1);
    end

    @(negedge clk);
    waddr = 4'd8; wdata = 32'h5555_AAAA; we = 1'b1;
    raddr1 = 4'd8; raddr2 = 4'd8;
    #1;
    tests++;
    if (rdata1 !== 32'h5555_AAAA || rdata2 !== 32'h5555_AAAA) begin
      errors++;
      $display("FAIL bypass p1=%h p2=%h exp 5555AAAA", rdata1, rdata2);
    end
    @(negedge clk);
    we = 1'b0; ref_reg[8] = 32'h5555_AAAA;
    chk(4'd8, 4'd8, "after the write commits");

    @(negedge clk);
    waddr = 4'd0; wdata = 32'h9999_9999; we = 1'b1;
    raddr1 = 4'd0; raddr2 = 4'd0;
    #1;
    tests++;
    if (rdata1 !== 32'b0 || rdata2 !== 32'b0) begin
      errors++;
      $display("FAIL r0 bypass leak: p1=%h p2=%h, expected 0", rdata1, rdata2);
    end
    @(negedge clk);
    we = 1'b0;

    @(negedge clk);
    waddr = 4'd5; wdata = 32'hFACE_FACE; we = 1'b1;
    raddr1 = 4'd6;
    #1;
    tests++;
    if (rdata1 !== ref_reg[6]) begin
      errors++;
      $display("FAIL false bypass: got %h exp %h", rdata1, ref_reg[6]);
    end
    @(negedge clk);
    we = 1'b0; ref_reg[5] = 32'hFACE_FACE;

    for (i = 0; i < 500; i++) begin
      wr($urandom_range(0, 15), $urandom);
      chk($urandom_range(0, 15), $urandom_range(0, 15), "random");
    end

    for (i = 0; i < 16; i++) ref_reg[i] = 32'b0;
    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);
    for (i = 0; i < 16; i++) chk(i[3:0], i[3:0], "post-reset2");

    $display("\n register_file_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end

endmodule
`timescale 1ns/1ps

module wb_mux_tb;

  logic [1:0]  wb_sel;
  logic [31:0] alu_res, load_data, pc_plus4;
  logic [31:0] wdata;

  integer errors = 0, tests = 0;

  wb_mux dut (
    .wb_sel(wb_sel), .alu_res(alu_res), .load_data(load_data),
    .pc_plus4(pc_plus4), .wdata(wdata)
  );

  task automatic chk(input string tag, input logic [1:0] s,
                     input logic [31:0] a, l, p, exp);
    wb_sel = s; alu_res = a; load_data = l; pc_plus4 = p;
    #1;
    tests++;
    if (wdata !== exp) begin
      errors++;
      $display("FAIL %-28s sel=%b got %h exp %h (alu=%h load=%h pc4=%h)",
               tag, s, wdata, exp, a, l, p);
    end
  endtask

  integer i;
  logic [31:0] a, l, p;
  logic [1:0]  s;

  initial begin

    chk("sel=00 -> alu_res",   2'b00, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h1111_1111);
    chk("sel=01 -> load_data", 2'b01, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h2222_2222);
    chk("sel=10 -> pc_plus4",  2'b10, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h3333_3333);
    chk("sel=11 -> alu_res",   2'b11, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h1111_1111);

    chk("rot sel=00", 2'b00, 32'hAAAA_0000, 32'hBBBB_0000, 32'hCCCC_0000, 32'hAAAA_0000);
    chk("rot sel=01", 2'b01, 32'hBBBB_0000, 32'hCCCC_0000, 32'hAAAA_0000, 32'hCCCC_0000);
    chk("rot sel=10", 2'b10, 32'hCCCC_0000, 32'hAAAA_0000, 32'hBBBB_0000, 32'hBBBB_0000);

    chk("add  -> alu result", 2'b00, 32'h0000_002A, 32'hDEAD_0000, 32'h0000_0104, 32'h0000_002A);
    chk("lw   -> load data",  2'b01, 32'h0000_1000, 32'hCAFE_F00D, 32'h0000_0104, 32'hCAFE_F00D);
    chk("jal  -> link value", 2'b10, 32'hDEAD_0000, 32'hDEAD_0001, 32'h0000_0104, 32'h0000_0104);

    chk("zero via 00",     2'b00, 32'h0000_0000, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 32'h0000_0000);
    chk("all ones via 01", 2'b01, 32'h0000_0000, 32'hFFFF_FFFF, 32'h0000_0000, 32'hFFFF_FFFF);
    chk("sign bit via 10", 2'b10, 32'hFFFF_FFFF, 32'h0000_0000, 32'h8000_0000, 32'h8000_0000);

    chk("load first",      2'b01, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_1000);
    chk("then alu",        2'b00, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_0004);
    chk("then link",       2'b10, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_9000);
    chk("alu repeat",      2'b00, 32'h0000_0004, 32'h0000_1000, 32'h0000_9000, 32'h0000_0004);

    for (i = 0; i < 3000; i++) begin
      a = $urandom; l = $urandom; p = $urandom;
      s = $urandom_range(0, 3);
      case (s)
        2'b01:   chk("random", s, a, l, p, l);
        2'b10:   chk("random", s, a, l, p, p);
        default: chk("random", s, a, l, p, a);
      endcase
    end

    $display("\n wb_mux_tb: %0d tests, %0d failures", tests, errors);
    if (errors == 0) $display("PASS");
    else             $display("%0d FAILURES", errors);
    $stop;
  end

endmodule
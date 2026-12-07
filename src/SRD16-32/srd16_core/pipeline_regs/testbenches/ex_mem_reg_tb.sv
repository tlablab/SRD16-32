module ex_mem_reg_tb;
    import srd16_pkg::*;

    logic clk, rst_n, en, clr;

    logic [31:0] alu_res_in, store_data_in, pc4_in;
    logic [3:0]  rd_in;
    ctrl_t       ctrl_in;

    logic [31:0] alu_res_out, store_data_out, pc4_out;
    logic [3:0]  rd_out;
    ctrl_t       ctrl_out;

    logic [31:0] e_alu_res, e_store_data, e_pc4;
    logic [3:0]  e_rd;
    ctrl_t       e_ctrl;

    int unsigned SEED = 32'hC0FFEE01;
    int errors = 0;
    int checks = 0;

    ex_mem_reg dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .en             (en),
        .clr            (clr),
        .alu_res_in     (alu_res_in),    .alu_res_out    (alu_res_out),
        .store_data_in  (store_data_in), .store_data_out (store_data_out),
        .pc4_in         (pc4_in),        .pc4_out        (pc4_out),
        .rd_in          (rd_in),         .rd_out         (rd_out),
        .ctrl_in        (ctrl_in),       .ctrl_out       (ctrl_out)
    );

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            e_alu_res <= '0; e_store_data <= '0; e_pc4 <= '0;
            e_rd      <= '0; e_ctrl       <= '0;
        end
        else if (en) begin
            e_alu_res <= alu_res_in; e_store_data <= store_data_in; e_pc4 <= pc4_in;
            e_rd      <= rd_in;      e_ctrl       <= ctrl_in;
        end
    end

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check(input string tag);
        checks++;
        if (alu_res_out    !== e_alu_res    || store_data_out !== e_store_data ||
            pc4_out        !== e_pc4         || rd_out         !== e_rd         ||
            ctrl_out       !== e_ctrl) begin
            errors++;
            $display("[%0t] MISMATCH (%s)", $time, tag);
            $display("   alu_res %h/%h  store_data %h/%h  pc4 %h/%h  rd %h/%h  ctrl %h/%h",
                     alu_res_out, e_alu_res, store_data_out, e_store_data,
                     pc4_out, e_pc4, rd_out, e_rd, ctrl_out, e_ctrl);
        end
    endtask

    task automatic drive_random;
        alu_res_in    = $urandom;  store_data_in = $urandom;  pc4_in = $urandom;
        rd_in         = $urandom;  ctrl_in       = ctrl_t'($urandom);
    endtask

    initial begin
        $srandom(SEED);
        $display("ex_mem_reg_tb: SEED=%08h", SEED);

        en = 1'b1; clr = 1'b0; rst_n = 1'b0;
        drive_random;
        @(posedge clk); #1; check("reset");

        rst_n = 1'b1; en = 1'b1; clr = 1'b0;
        drive_random;
        @(posedge clk); #1; check("latch");

        en = 1'b0;
        drive_random;
        @(posedge clk); #1; check("hold");

        en = 1'b1; clr = 1'b1;
        drive_random;
        @(posedge clk); #1; check("clr_over_en");

        clr = 1'b0;
        for (int i = 0; i < 500; i++) begin
            rst_n = ($urandom_range(0, 19) != 0);
            en    = ($urandom_range(0, 3)  != 0);
            clr   = ($urandom_range(0, 6)  == 0);
            drive_random;
            @(posedge clk); #1; check($sformatf("rand[%0d]", i));
        end

        $display("ex_mem_reg_tb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("ex_mem_reg_tb: PASS");
        else             $display("ex_mem_reg_tb: FAIL");
        $stop;
    end

endmodule
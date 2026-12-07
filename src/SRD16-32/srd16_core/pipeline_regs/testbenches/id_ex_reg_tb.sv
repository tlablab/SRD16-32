module id_ex_reg_tb;
    import srd16_pkg::*;

    logic clk, rst_n, en, clr;

    logic [31:0] rs1_val_in, rs2_val_in, imm_in, pc_in, pc4_in;
    logic [3:0]  rs1_id_in, rs2_id_in, rd_in;
    ctrl_t       ctrl_in;

    logic [31:0] rs1_val_out, rs2_val_out, imm_out, pc_out, pc4_out;
    logic [3:0]  rs1_id_out, rs2_id_out, rd_out;
    ctrl_t       ctrl_out;

    logic [31:0] e_rs1_val, e_rs2_val, e_imm, e_pc, e_pc4;
    logic [3:0]  e_rs1_id, e_rs2_id, e_rd;
    ctrl_t       e_ctrl;

    int unsigned SEED = 32'hC0FFEE01;
    int errors = 0;
    int checks = 0;

    id_ex_reg dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .en         (en),
        .clr        (clr),
        .rs1_val_in (rs1_val_in), .rs2_val_in (rs2_val_in), .imm_in (imm_in),
        .pc_in      (pc_in),      .pc4_in     (pc4_in),
        .rs1_id_in  (rs1_id_in),  .rs2_id_in  (rs2_id_in), .rd_in  (rd_in),
        .ctrl_in    (ctrl_in),
        .rs1_val_out(rs1_val_out), .rs2_val_out(rs2_val_out), .imm_out(imm_out),
        .pc_out     (pc_out),      .pc4_out    (pc4_out),
        .rs1_id_out (rs1_id_out),  .rs2_id_out (rs2_id_out), .rd_out (rd_out),
        .ctrl_out   (ctrl_out)
    );

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            e_rs1_val <= '0; e_rs2_val <= '0; e_imm <= '0;
            e_pc      <= '0; e_pc4     <= '0;
            e_rs1_id  <= '0; e_rs2_id  <= '0; e_rd  <= '0;
            e_ctrl    <= '0;
        end
        else if (en) begin
            e_rs1_val <= rs1_val_in; e_rs2_val <= rs2_val_in; e_imm <= imm_in;
            e_pc      <= pc_in;      e_pc4     <= pc4_in;
            e_rs1_id  <= rs1_id_in;  e_rs2_id  <= rs2_id_in;  e_rd  <= rd_in;
            e_ctrl    <= ctrl_in;
        end
    end

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check(input string tag);
        checks++;
        if (rs1_val_out !== e_rs1_val || rs2_val_out !== e_rs2_val ||
            imm_out     !== e_imm     || pc_out      !== e_pc      ||
            pc4_out     !== e_pc4     || rs1_id_out  !== e_rs1_id  ||
            rs2_id_out  !== e_rs2_id  || rd_out      !== e_rd      ||
            ctrl_out    !== e_ctrl) begin
            errors++;
            $display("[%0t] MISMATCH (%s)", $time, tag);
            $display("   rs1_val %h/%h  rs2_val %h/%h  imm %h/%h",
                     rs1_val_out, e_rs1_val, rs2_val_out, e_rs2_val, imm_out, e_imm);
            $display("   pc %h/%h  pc4 %h/%h  ids %h%h%h/%h%h%h  ctrl %h/%h",
                     pc_out, e_pc, pc4_out, e_pc4,
                     rs1_id_out, rs2_id_out, rd_out, e_rs1_id, e_rs2_id, e_rd,
                     ctrl_out, e_ctrl);
        end
    endtask

    task automatic drive_random;
        rs1_val_in = $urandom;  rs2_val_in = $urandom;  imm_in = $urandom;
        pc_in      = $urandom;  pc4_in     = $urandom;
        rs1_id_in  = $urandom;  rs2_id_in  = $urandom;  rd_in  = $urandom;
        ctrl_in    = ctrl_t'($urandom);
    endtask

    initial begin
        $srandom(SEED);
        $display("id_ex_reg_tb: SEED=%08h", SEED);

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

        $display("id_ex_reg_tb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("id_ex_reg_tb: PASS");
        else             $display("id_ex_reg_tb: FAIL");
        $stop;
    end

endmodule
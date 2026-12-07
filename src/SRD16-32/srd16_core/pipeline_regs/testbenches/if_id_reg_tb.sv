module if_id_reg_tb;

    logic clk, rst_n, en, clr;

    logic [31:0] pc_in, pc4_in;
    logic        valid_in;
    logic [31:0] pc_out, pc4_out;
    logic        valid_out;

    logic [31:0] e_pc, e_pc4;
    logic        e_valid;

    int unsigned SEED = 32'hC0FFEE01;
    int errors = 0;
    int checks = 0;

    if_id_reg dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .en        (en),
        .clr       (clr),
        .pc_in     (pc_in),    .pc_out    (pc_out),
        .pc4_in    (pc4_in),   .pc4_out   (pc4_out),
        .valid_in  (valid_in), .valid_out (valid_out)
    );

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            e_pc <= '0; e_pc4 <= '0; e_valid <= 1'b0;
        end
        else if (en) begin
            e_pc <= pc_in; e_pc4 <= pc4_in; e_valid <= valid_in;
        end
    end

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check(input string tag);
        checks++;
        if (pc_out !== e_pc || pc4_out !== e_pc4 || valid_out !== e_valid) begin
            errors++;
            $display("[%0t] MISMATCH (%s)  pc %h/%h  pc4 %h/%h  valid %b/%b",
                     $time, tag, pc_out, e_pc, pc4_out, e_pc4, valid_out, e_valid);
        end
    endtask

    task automatic drive_random;
        pc_in = $urandom;  pc4_in = $urandom;  valid_in = $urandom;
    endtask

    initial begin
        $srandom(SEED);
        $display("if_id_reg_tb: SEED=%08h", SEED);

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

        $display("if_id_reg_tb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("if_id_reg_tb: PASS");
        else             $display("if_id_reg_tb: FAIL");
        $stop;
    end

endmodule
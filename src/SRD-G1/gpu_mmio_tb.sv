`timescale 1ns/1ps

module gpu_mmio_tb;

    localparam int CMD_WORDS = 256;
    localparam logic [31:0] BASE_REGS = 32'h0000_2030;
    localparam logic [31:0] BASE_CMD  = 32'h0000_3000;

    logic        clk = 1'b0;
    logic        rst_n = 1'b0;

    logic        sel = 1'b0;
    logic [31:0] addr = '0;
    logic [31:0] wdata = '0;
    logic        we = 1'b0;
    logic        req = 1'b0;
    logic [31:0] rdata;
    logic        ready;

    logic        gpu_run, gpu_clr;
    logic        gpu_idle = 1'b1;
    logic        gpu_clr_busy = 1'b0;
    logic        gpu_unsupported = 1'b0;
    logic        gpu_frame_tick = 1'b0;

    logic [15:0] cmd_addr = '0;
    logic        cmd_re = 1'b0;
    logic [31:0] cmd_data;

    always #5 clk = ~clk;

    gpu_mmio #(.CMD_WORDS(CMD_WORDS)) dut (
        .clk(clk), .rst_n(rst_n),
        .sel(sel), .addr(addr), .wdata(wdata), .we(we), .req(req),
        .rdata(rdata), .ready(ready),
        .gpu_run(gpu_run), .gpu_clr(gpu_clr),
        .gpu_idle(gpu_idle), .gpu_clr_busy(gpu_clr_busy),
        .gpu_unsupported(gpu_unsupported), .gpu_frame_tick(gpu_frame_tick),
        .cmd_addr(cmd_addr), .cmd_re(cmd_re), .cmd_data(cmd_data)
    );

    int fd, errors = 0, checks = 0;

    int run_cycles = 0, clr_cycles = 0;
    always @(posedge clk) if (rst_n) begin
        if (gpu_run) run_cycles++;
        if (gpu_clr) clr_cycles++;
    end

    task automatic mmio_write(input logic [31:0] a, input logic [31:0] d);
        @(negedge clk);
        sel = 1'b1; req = 1'b1; we = 1'b1; addr = a; wdata = d;
        @(negedge clk);
        sel = 1'b0; req = 1'b0; we = 1'b0;
    endtask

    task automatic mmio_read(input logic [31:0] a, output logic [31:0] d);
        @(negedge clk);
        sel = 1'b1; req = 1'b1; we = 1'b0; addr = a;
        #1;
        d = rdata;
        @(negedge clk);
        sel = 1'b0; req = 1'b0;
    endtask

    task automatic gpu_fetch(input int word_idx, output logic [31:0] d);
        @(negedge clk);
        cmd_addr = 16'(word_idx); cmd_re = 1'b1;
        @(negedge clk);
        cmd_re = 1'b0;
        #1;
        d = cmd_data;
    endtask

    task automatic expect_eq(input string tag, input logic [31:0] got,
                             input logic [31:0] want);
        checks++;
        if (got !== want) begin
            $fdisplay(fd, "  [FAIL] %s: got %08h, expected %08h", tag, got, want);
            errors++;
        end else
            $fdisplay(fd, "  [PASS] %-34s %08h", tag, got);
    endtask

    task automatic expect_int(input string tag, input int got, input int want);
        checks++;
        if (got !== want) begin
            $fdisplay(fd, "  [FAIL] %s: got %0d, expected %0d", tag, got, want);
            errors++;
        end else
            $fdisplay(fd, "  [PASS] %-34s %0d", tag, got);
    endtask

    logic [31:0] v;
    int          frames_pre;

    initial begin
        fd = $fopen("gpu_mmio_tb.log", "w");
        $fdisplay(fd, "=== gpu_mmio_tb ===");
        $fdisplay(fd, "");

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: CTRL doorbells are one-cycle pulses");
        run_cycles = 0; clr_cycles = 0;
        mmio_write(BASE_REGS + 0, 32'h1);
        repeat (10) @(posedge clk);
        expect_int("run asserted for N cycles", run_cycles, 1);
        expect_int("clr not asserted",          clr_cycles, 0);

        run_cycles = 0; clr_cycles = 0;
        mmio_write(BASE_REGS + 0, 32'h2);
        repeat (10) @(posedge clk);
        expect_int("clr asserted for N cycles", clr_cycles, 1);
        expect_int("run not asserted",          run_cycles, 0);

        run_cycles = 0; clr_cycles = 0;
        mmio_write(BASE_REGS + 0, 32'h3);
        repeat (10) @(posedge clk);
        expect_int("both: run cycles", run_cycles, 1);
        expect_int("both: clr cycles", clr_cycles, 1);

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: writing 0 to CTRL does nothing");
        run_cycles = 0; clr_cycles = 0;
        mmio_write(BASE_REGS + 0, 32'h0);
        repeat (10) @(posedge clk);
        expect_int("run cycles", run_cycles, 0);
        expect_int("clr cycles", clr_cycles, 0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: STATUS reflects the GPU");
        gpu_idle = 1'b1; gpu_clr_busy = 1'b0; gpu_unsupported = 1'b0;
        @(negedge clk);
        mmio_read(BASE_REGS + 4, v);
        expect_eq("idle only", v, 32'h1);

        gpu_idle = 1'b0; gpu_clr_busy = 1'b1;
        @(negedge clk);
        mmio_read(BASE_REGS + 4, v);
        expect_eq("clearing, not idle", v, 32'h2);

        gpu_clr_busy = 1'b0; gpu_unsupported = 1'b1;
        @(negedge clk);
        mmio_read(BASE_REGS + 4, v);
        expect_eq("unsupported flagged", v, 32'h4);

        gpu_idle = 1'b1;
        @(negedge clk);
        mmio_read(BASE_REGS + 4, v);
        expect_eq("idle + unsupported", v, 32'h5);
        gpu_unsupported = 1'b0;

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: FRAMES counts scanout frames");
        mmio_read(BASE_REGS + 8, v);
        frames_pre = int'(v);
        for (int k = 0; k < 5; k++) begin
            @(negedge clk); gpu_frame_tick = 1'b1;
            @(negedge clk); gpu_frame_tick = 1'b0;
            repeat (3) @(negedge clk);
        end
        mmio_read(BASE_REGS + 8, v);
        expect_int("frames advanced by", int'(v) - frames_pre, 5);

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: display list written by the CPU, read by the GPU");
        for (int k = 0; k < 8; k++)
            mmio_write(BASE_CMD + 32'(k*4), 32'hC0DE_0000 + 32'(k));
        for (int k = 0; k < 8; k++) begin
            gpu_fetch(k, v);
            expect_eq($sformatf("cmd word %0d", k), v, 32'hC0DE_0000 + 32'(k));
        end

        mmio_write(BASE_CMD + 32'(200*4), 32'hBEEF_00C8);
        gpu_fetch(200, v);
        expect_eq("cmd word 200", v, 32'hBEEF_00C8);

        $fdisplay(fd, "");
        $fdisplay(fd, "T6: command RAM is write-only from the CPU");
        mmio_read(BASE_CMD + 0, v);
        expect_eq("read of a written word", v, 32'h0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T7: writes are ignored when sel is low");
        run_cycles = 0;
        @(negedge clk);
        sel = 1'b0; req = 1'b1; we = 1'b1;
        addr = BASE_REGS + 0; wdata = 32'h1;
        @(negedge clk);
        req = 1'b0; we = 1'b0;
        repeat (5) @(posedge clk);
        expect_int("run cycles with sel low", run_cycles, 0);

        @(negedge clk);
        sel = 1'b0; req = 1'b1; we = 1'b1;
        addr = BASE_CMD + 0; wdata = 32'hDEAD_BEEF;
        @(negedge clk);
        req = 1'b0; we = 1'b0;
        gpu_fetch(0, v);
        expect_eq("cmd word 0 unchanged", v, 32'hC0DE_0000);

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  checks : %0d", checks);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== gpu_mmio_tb ===");
        $display("  checks : %0d", checks);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote gpu_mmio_tb.log");
        $display("");
        $stop;
    end

endmodule

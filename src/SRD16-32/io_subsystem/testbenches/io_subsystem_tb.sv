`timescale 1ns/1ps

module io_subsystem_tb;
    import gpu_pkg::*;

    logic        clk = 1'b0;
    logic        rst_n = 1'b0;

    logic [31:0] addr = '0, wdata = '0;
    logic        we = 1'b0, req = 1'b0;
    logic [31:0] rdata;
    logic        ready;

    logic        uart_rx = 1'b1, uart_tx;
    logic [7:0]  gpio_in = 8'h00, gpio_out;
    logic        irq;

    logic        gpu_run, gpu_clr;
    logic        gpu_idle = 1'b1, gpu_clr_busy = 1'b0, gpu_unsupported = 1'b0;
    logic        gpu_frame_tick = 1'b0;
    logic [15:0] cmd_addr = '0;
    logic        cmd_re = 1'b0;
    logic [31:0] cmd_data;

    always #5 clk = ~clk;

    io_subsystem dut (
        .clk(clk), .rst_n(rst_n),
        .addr(addr), .wdata(wdata), .we(we), .req(req),
        .rdata(rdata), .ready(ready),
        .uart_rx(uart_rx), .uart_tx(uart_tx),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .irq(irq),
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

    task automatic wr(input logic [31:0] a, input logic [31:0] d);
        @(negedge clk);
        req = 1'b1; we = 1'b1; addr = a; wdata = d;
        @(negedge clk);
        req = 1'b0; we = 1'b0;
    endtask

    task automatic rd(input logic [31:0] a, output logic [31:0] d);
        @(negedge clk);
        req = 1'b1; we = 1'b0; addr = a;
        @(posedge clk);
        @(negedge clk);
        req = 1'b0;
        d = rdata;
    endtask

    task automatic fetch(input int idx, output logic [31:0] d);
        @(negedge clk);
        cmd_addr = 16'(idx); cmd_re = 1'b1;
        @(negedge clk);
        cmd_re = 1'b0;
        #1;
        d = cmd_data;
    endtask

    task automatic chk(input string tag, input logic [31:0] got,
                       input logic [31:0] want);
        checks++;
        if (got !== want) begin
            $fdisplay(fd, "  [FAIL] %s: got %08h expected %08h", tag, got, want);
            errors++;
        end else
            $fdisplay(fd, "  [PASS] %-32s %08h", tag, got);
    endtask

    task automatic chki(input string tag, input int got, input int want);
        checks++;
        if (got !== want) begin
            $fdisplay(fd, "  [FAIL] %s: got %0d expected %0d", tag, got, want);
            errors++;
        end else
            $fdisplay(fd, "  [PASS] %-32s %0d", tag, got);
    endtask

    logic [31:0] v;

    initial begin
        fd = $fopen("io_subsystem_tb.log", "w");
        $fdisplay(fd, "=== io_subsystem_tb ===");
        $fdisplay(fd, "");

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: GPIO still works after the decode change");
        wr(32'h2000, 32'h0000_002A);
        chk("gpio_out pins", {24'h0, gpio_out}, 32'h2A);
        rd(32'h2000, v);
        chk("read back OUT", v, 32'h2A);
        gpio_in = 8'h5C;
        repeat (4) @(negedge clk);
        rd(32'h2004, v);
        chk("read IN", v, 32'h5C);
        wr(32'h2008, 32'h0000_00FF);
        rd(32'h2008, v);
        chk("read back DIR", v, 32'hFF);

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: GPU registers at 0x2030");
        gpu_idle = 1'b1; gpu_clr_busy = 1'b0; gpu_unsupported = 1'b0;
        rd(32'h2034, v);
        chk("STATUS: idle", v, 32'h1);
        gpu_idle = 1'b0; gpu_unsupported = 1'b1;
        rd(32'h2034, v);
        chk("STATUS: unsupported", v, 32'h4);
        gpu_idle = 1'b1; gpu_unsupported = 1'b0;

        for (int k = 0; k < 3; k++) begin
            @(negedge clk); gpu_frame_tick = 1'b1;
            @(negedge clk); gpu_frame_tick = 1'b0;
        end
        rd(32'h2038, v);
        chk("FRAMES", v, 32'h3);

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: doorbell is a one-cycle pulse");
        run_cycles = 0; clr_cycles = 0;
        wr(32'h2030, 32'h1);
        repeat (8) @(posedge clk);
        chki("run pulse cycles", run_cycles, 1);
        run_cycles = 0; clr_cycles = 0;
        wr(32'h2030, 32'h2);
        repeat (8) @(posedge clk);
        chki("clr pulse cycles", clr_cycles, 1);

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: command RAM at 0x3000, read by the GPU");
        for (int k = 0; k < 6; k++)
            wr(32'h3000 + 32'(k*4), 32'hA5A5_0000 + 32'(k));
        for (int k = 0; k < 6; k++) begin
            fetch(k, v);
            chk($sformatf("cmd word %0d", k), v, 32'hA5A5_0000 + 32'(k));
        end
        wr(32'h33FC, 32'h1234_00FF);
        fetch(255, v);
        chk("cmd word 255", v, 32'h1234_00FF);

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: regions do not overlap");
        rd(32'h2000, v);
        chk("GPIO OUT survived cmd writes", v, 32'h2A);
        wr(32'h2000, 32'h0000_0011);
        fetch(0, v);
        chk("cmd word 0 survived GPIO write", v, 32'hA5A5_0000);
        rd(32'h3000, v);
        chk("cmd region reads as zero", v, 32'h0);

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  checks : %0d", checks);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== io_subsystem_tb ===");
        $display("  checks : %0d", checks);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote io_subsystem_tb.log");
        $display("");
        $stop;
    end

endmodule
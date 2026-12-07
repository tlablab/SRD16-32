`timescale 1ns/1ps

module srd16_soc_tb;

    localparam realtime CLK_PERIOD = 37.037ns;
    localparam logic [31:0] HALT_ADDR = 32'h0000_1ffc;

    string  prog_file = "t9_dual_display.hex";
    int     max_cycles = 2_000_000;
    bit     do_trace   = 1'b0;
    string  data_file   = "";
    int     fbdump_frame = -1;
    bit     verbose    = 1'b0;
    bit     no_halt    = 1'b0;

    logic clk_in   = 1'b0;
    logic rst_n_in = 1'b0;
    logic uart_rx_pin = 1'b1;
    logic uart_tx_pin;
    logic [5:0] led;

    tri1 [7:0] gpio_a, gpio_b, gpio_c, gpio_d;
    logic [7:0] drv_a = 8'hzz, drv_b = 8'hzz, drv_c = 8'hzz, drv_d = 8'hzz;
    assign gpio_a = drv_a;
    assign gpio_b = drv_b;
    assign gpio_c = drv_c;
    assign gpio_d = drv_d;

    tri1 oled_scl;
    tri1 oled_sda;
    tri1 oled2_scl;
    tri1 oled2_sda;

    always #(CLK_PERIOD/2) clk_in = ~clk_in;

    srd16_gpu_top dut (
        .clk_in      (clk_in),
        .rst_n_in    (rst_n_in),
        .oled_scl    (oled_scl),
        .oled_sda    (oled_sda),
        .oled2_scl   (oled2_scl),
        .oled2_sda   (oled2_sda),
        .uart_rx_pin (uart_rx_pin),
        .uart_tx_pin (uart_tx_pin),
        .gpio_a      (gpio_a),
        .gpio_b      (gpio_b),
        .gpio_c      (gpio_c),
        .gpio_d      (gpio_d),
        .led         (led)
    );

    `define CORE  dut.u_core
    `define IMEM  dut.u_mem.u_imem
    `define DMEM  dut.u_mem.u_dmem
    `define IO    dut.u_io
    `define REGS  `CORE.u_regfile.u_array.regs

    int      cycles       = 0;
    int      retired      = 0;
    bit      halted       = 1'b0;
    logic [31:0] halt_code = 32'h0;
    int      fd_log, fd_trace;

    int      n_irq_taken   = 0;
    int      n_reti        = 0;
    int      n_gpu_run     = 0;
    int      n_gpu_clr     = 0;
    int      n_frame_tick  = 0;
    int      n_frame_tick1 = 0;
    int      n_mmio_write  = 0;
    int      n_mmio_read   = 0;
    int      n_i2c_start   = 0;
    int      n_uart_tx     = 0;
    logic [3:0] last_vector = 4'h0;

    logic [31:0] dmem_shadow [0:2047];
    bit          dmem_written [0:2047];

    function automatic string halt_meaning(input logic [31:0] code);
        if (code == 32'h0) return "PASS -- every check in the program succeeded";
        else               return $sformatf(
            "FAIL -- first failing check ID = %0d (search the .s for 'li r3, %0d')",
            code, code);
    endfunction

    initial begin
        void'($value$plusargs("PROG=%s",   prog_file));
        void'($value$plusargs("MAXCYC=%d", max_cycles));
        // +DATA=<file>   preload a dmem image (font, vertex tables, ...)
        // +FBDUMP=<n>    render BOTH panels as ASCII art at OLED frame n
        void'($value$plusargs("DATA=%s",   data_file));
        void'($value$plusargs("FBDUMP=%d", fbdump_frame));
        do_trace = $test$plusargs("TRACE");
        verbose  = $test$plusargs("VERBOSE");
        no_halt  = $test$plusargs("NOHALT");
    end

    initial begin
        #0;
        for (int i = 0; i < 2048; i++) begin
            `IMEM.mem[i] = 32'h0;
            dmem_shadow[i] = 32'h0;
            dmem_written[i] = 1'b0;
        end
        $readmemh(prog_file, `IMEM.mem);

        if (`IMEM.mem[0] === 32'h0 || `IMEM.mem[0] === 32'hxxxxxxxx) begin
            $display("");
            $display("========================================================");
            $display(" FATAL: could not load a program from '%s'", prog_file);
            $display("   mem[0] = %h (expected a non-zero instruction)",
                     `IMEM.mem[0]);
            $display("   $readmemh resolves relative paths against the");
            $display("   SIMULATOR's working directory, which is usually the");
            $display("   project root, not the folder holding this file.");
            $display("   Use an absolute path or copy the .hex next to the");
            $display("   simulation working directory.");
            $display("========================================================");
            $display("");
            $finish;
        end
        $display("loaded '%s', mem[0]=%h", prog_file, `IMEM.mem[0]);

        // Optional dmem preload. Programs that need tables (d7's font,
        // d5/d6/d8's vertex data) supply them with +DATA rather than relying
        // on SRD16_DMEM_FILE, so one compiled testbench runs everything.
        if (data_file != "") begin
            $readmemh(data_file, `DMEM.mem);
            $display("loaded dmem image '%s'", data_file);
        end
    end
    
    int n_dbg = 0;
    always @(posedge dut.clk) begin
        if (dut.rst_n && n_dbg < 40) begin
            if (dut.gpu_clr) begin
                $display("[%0t] CLR   target=%0d", $time, dut.gpu_target);
                n_dbg <= n_dbg + 1;
            end
            if (dut.gpu_run) begin
                $display("[%0t] RUN   target=%0d  idle=%0d",
                         $time, dut.gpu_target, dut.gpu_idle);
                n_dbg <= n_dbg + 1;
            end
            if (dut.frame_tick)
                $display("[%0t] VSYNC0 front=%0d", $time, dut.front);
        end
    end
    
    always @(posedge dut.clk) begin
        if (dut.rst_n) begin
            cycles <= cycles + 1;

            if (`CORE.wb_ctrl != '0) retired <= retired + 1;

            if (`CORE.irq_accept) begin
                n_irq_taken <= n_irq_taken + 1;
                last_vector <= `CORE.irq_vector;
            end
            if (`CORE.ex_is_reti && !`CORE.pc_stall) n_reti <= n_reti + 1;

            if (dut.gpu_run)  n_gpu_run  <= n_gpu_run + 1;
            if (dut.gpu_clr)  n_gpu_clr  <= n_gpu_clr + 1;
            if (dut.frame_tick)  n_frame_tick  <= n_frame_tick  + 1;
            if (dut.frame_tick1) n_frame_tick1 <= n_frame_tick1 + 1;

            if (dut.mmio_req &&  dut.mmio_we) n_mmio_write <= n_mmio_write + 1;
            if (dut.mmio_req && !dut.mmio_we) n_mmio_read  <= n_mmio_read  + 1;
        end
    end

    always @(negedge oled_sda) if (oled_scl === 1'b1) n_i2c_start++;
    always @(negedge uart_tx_pin) n_uart_tx++;

    always @(posedge dut.clk) begin
        if (dut.rst_n && dut.u_mem.ram_we) begin
            automatic int widx = dut.dmem_addr[12:2];
            automatic logic [31:0] cur = dmem_shadow[widx];
            if (dut.dmem_be[0]) cur[ 7: 0] = dut.dmem_wdata[ 7: 0];
            if (dut.dmem_be[1]) cur[15: 8] = dut.dmem_wdata[15: 8];
            if (dut.dmem_be[2]) cur[23:16] = dut.dmem_wdata[23:16];
            if (dut.dmem_be[3]) cur[31:24] = dut.dmem_wdata[31:24];
            dmem_shadow[widx]  <= cur;
            dmem_written[widx] <= 1'b1;
        end
    end

    always @(posedge dut.clk) begin
        if (dut.rst_n && dut.dmem_req && dut.dmem_we && !halted && !no_halt) begin
            if ((dut.dmem_addr & 32'hFFFF_FFFC) == HALT_ADDR) begin
                halt_code <= dut.dmem_wdata;
                halted    <= 1'b1;
            end
        end
    end

    // ==================== FRAMEBUFFER DUMP, BOTH PANELS ====================
    //
    // Renders the displayed bank of each panel as ASCII art at the requested
    // OLED frame. u_fb0 is the main viewport (double buffered, bank follows
    // `front`); u_fb1 is the HUD (single buffered, bank always 0).
    //
    // For t9_dual_display this IS the test: panel 0 should show a border and
    // a moving box, panel 1 four static stripes and a left bar. A stripe on
    // panel 0, or a box on panel 1, means a write enable or clear is leaking
    // across the target select.
    //
    // ---------------------------------------------------------------------
    // WHY $write AND NOT STRING CONCATENATION
    //
    // The obvious way to build each row is
    //     string ln = ""; for (x...) ln = {ln, "#"};
    // which is legal SystemVerilog and CRASHES ModelSim here -- 128 chars x
    // 64 rows x 2 panels is 16,384 dynamic string reallocations, and it takes
    // the simulator down with no error message at all.
    //
    // $write emits directly with no allocation. Slower per call, but it does
    // not fall over.
    //
    // The `dumped` flag makes this a ONE-SHOT. frame_tick is a pulse, so the
    // guard below would normally match for a single cycle -- but a stuck or
    // multi-cycle tick would otherwise re-dump 64 rows every clock, which is
    // its own way to hang a run.
    bit dumped = 1'b0;

    task automatic dump_panel(input string label, input bit is_hud, input bit bank);
        $display("=== %s @frame %0d, bank %0d ===", label, n_frame_tick, bank);
        for (int yy = 0; yy < 64; yy++) begin
            for (int xx = 0; xx < 128; xx++) begin
                if (is_hud)
                    $write("%s", dut.u_gpu.u_fb1.mem[{bank, yy[5:0], xx[6:0]}]
                                 ? "#" : ".");
                else
                    $write("%s", dut.u_gpu.u_fb0.mem[{bank, yy[5:0], xx[6:0]}]
                                 ? "#" : ".");
            end
            $display("");
        end
    endtask

    always @(posedge dut.clk) begin
        if (dut.rst_n && !dumped && dut.frame_tick
            && (fbdump_frame >= 0) && (n_frame_tick == fbdump_frame)) begin
            dumped <= 1'b1;
            dump_panel("PANEL 0 (viewport)", 1'b0, dut.front);
            dump_panel("PANEL 1 (HUD)",      1'b1, 1'b0);
        end
    end

    always @(posedge dut.clk) begin
        if (dut.rst_n && do_trace && (`CORE.wb_ctrl != '0)) begin
            automatic string s = $sformatf(
                "%8d  pc=%08h  rd=%2d  data=%08h  irq=%b",
                cycles, `CORE.wb_next_pc - 32'd4, `CORE.wb_rd,
                `CORE.wb_data, `CORE.irq_accept);
            $fdisplay(fd_trace, "%s", s);
            if (verbose) $display("%s", s);
        end
    end

    task automatic dump_report();
        int n_changed;
        $fdisplay(fd_log, "");
        $fdisplay(fd_log, "================ REGISTERS ================");
        for (int i = 0; i < 16; i++)
            $fdisplay(fd_log, "  r%0d%s = %08h", i, (i < 10) ? " " : "", `REGS[i]);

        $fdisplay(fd_log, "");
        $fdisplay(fd_log, "============ DATA MEMORY (changed) ============");
        n_changed = 0;
        for (int i = 0; i < 2048; i++) begin
            if (dmem_written[i]) begin
                $fdisplay(fd_log, "  %08h = %08h", i*4, dmem_shadow[i]);
                n_changed++;
            end
        end
        if (n_changed == 0) $fdisplay(fd_log, "  (none)");

        $fdisplay(fd_log, "");
        $fdisplay(fd_log, "================ SoC ACTIVITY ================");
        $fdisplay(fd_log, "  instructions retired : %0d", retired);
        $fdisplay(fd_log, "  clock cycles         : %0d", cycles);
        if (retired > 0)
            $fdisplay(fd_log, "  cycles per instr     : %.2f",
                      real'(cycles) / real'(retired));
        $fdisplay(fd_log, "  MMIO writes / reads  : %0d / %0d",
                  n_mmio_write, n_mmio_read);
        $fdisplay(fd_log, "  interrupts taken     : %0d (last vector %0d)",
                  n_irq_taken, last_vector);
        $fdisplay(fd_log, "  RETI executed        : %0d", n_reti);
        $fdisplay(fd_log, "  GPU run / clear      : %0d / %0d",
                  n_gpu_run, n_gpu_clr);
        $fdisplay(fd_log, "  OLED frames done     : %0d", n_frame_tick);
        $fdisplay(fd_log, "  GPU target (0=vp,1=hud): %0d", dut.gpu_target);
        $fdisplay(fd_log, "  panel1 frames / nack : %0d / %0b",
                  n_frame_tick1, dut.nack1);
        $fdisplay(fd_log, "  I2C START conditions : %0d", n_i2c_start);
        $fdisplay(fd_log, "  UART TX edges        : %0d", n_uart_tx);
        $fdisplay(fd_log, "  LED pins (active low): %b", led);
        $fdisplay(fd_log, "  GPIO A pads / DDR    : %b / %b",
                  gpio_a, dut.pin_oe_a);
        $fdisplay(fd_log, "  GPIO C pads (INT0/1) : %b", gpio_c);
        $fdisplay(fd_log, "  OLED nack flag       : %b  %s",
                  dut.nack,
                  dut.nack ? "(EXPECTED: no SSD1306 model on the bus)" : "");

        $fdisplay(fd_log, "");
        $fdisplay(fd_log, "=================== RESULT ===================");
        if (halted) begin
            $fdisplay(fd_log, "  halted with code %0d (0x%08h)", halt_code, halt_code);
            $fdisplay(fd_log, "  %s", halt_meaning(halt_code));
        end else if (no_halt) begin
            $fdisplay(fd_log, "  ran the full budget (+NOHALT set) -- no halt expected");
        end else begin
            $fdisplay(fd_log, "  NO HALT within %0d cycles.", max_cycles);
            $fdisplay(fd_log, "  The program never stored to 0x1ffc. Either it is");
            $fdisplay(fd_log, "  an endless program (use +NOHALT), or it hung.");
            $fdisplay(fd_log, "  Check: did it reach the code you expected?");
            $fdisplay(fd_log, "  Retired %0d instructions in that time.", retired);
        end
    endtask

    task automatic console_summary();
        $display("");
        $display("=== srd16_soc_tb : %s ===", prog_file);
        $display("  retired %0d instr in %0d cycles", retired, cycles);
        $display("  irqs taken %0d, RETI %0d, GPU runs %0d, OLED frames %0d",
                 n_irq_taken, n_reti, n_gpu_run, n_frame_tick);
        if (halted)
            $display("  HALT CODE %0d -- %s", halt_code, halt_meaning(halt_code));
        else if (no_halt)
            $display("  ran to budget (+NOHALT)");
        else
            $display("  *** NO HALT within %0d cycles ***", max_cycles);
        $display("  wrote soc_tb.log%s", do_trace ? " and soc_trace.log" : "");
        $display("");
    endtask

    initial begin
        fd_log = $fopen("soc_tb.log", "w");
        if (do_trace) fd_trace = $fopen("soc_trace.log", "w");

        $fdisplay(fd_log, "=== srd16_soc_tb ===");
        $fdisplay(fd_log, "program : %s", prog_file);
        $fdisplay(fd_log, "budget  : %0d cycles", max_cycles);
        $fdisplay(fd_log, "");

        rst_n_in = 1'b0;
        repeat (5) @(negedge clk_in);
        rst_n_in = 1'b1;
        $fdisplay(fd_log, "reset released");

        drv_b = 8'bzzzz_0000;

        while (!halted && cycles < max_cycles) @(posedge dut.clk);

        repeat (10) @(posedge dut.clk);

        dump_report();
        $fclose(fd_log);
        if (do_trace) $fclose(fd_trace);

        console_summary();
        $stop;
    end

endmodule
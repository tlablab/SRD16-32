`timescale 1ns/1ps

module srd16_top_tb;

    logic       clk_in  = 1'b0;
    logic       rst_n_in = 1'b0;
    logic [5:0] led;

    always #18.5 clk_in = ~clk_in;

    srd16_top #(.IMEM_INIT("fib_leds_sim.hex")) dut (
        .clk_in   (clk_in),
        .rst_n_in (rst_n_in),
        .led      (led)
    );

    localparam int NEXP = 8;
    logic [5:0] expected [NEXP] = '{6'd0, 6'd1, 6'd1, 6'd2, 6'd3, 6'd5, 6'd8, 6'd13};

    int  seen  = 0;
    int  errs  = 0;
    int  fd;
    logic [5:0] led_val;
    logic [5:0] led_val_q;

    assign led_val = ~led;

    always @(posedge dut.clk) begin
        if (dut.dmem_req || dut.dmem_we) begin
            $fdisplay(fd, "[%0t] CORE  req=%b we=%b addr=%08h wdata=%08h",
                      $time, dut.dmem_req, dut.dmem_we, dut.dmem_addr, dut.dmem_wdata);
            $fdisplay(fd, "        DECODE sel_mmio=%b        (needs 1 for 0x2000)",
                      dut.u_mem.sel_mmio);
            $fdisplay(fd, "        MMIO   req=%b we=%b addr=%08h  (needs we=1)",
                      dut.mmio_req, dut.mmio_we, dut.mmio_addr);
            $fdisplay(fd, "        GPIO   sel=%b  -> gpio_out=%02h  led=%b",
                      dut.u_io.sel_gpio, dut.gpio_out_val, led);
            if (dut.dmem_we && !dut.dmem_req)
                $fdisplay(fd, "        *** dmem_we high but dmem_req LOW -- bus_mux gates mmio_we on core_req: WRITE DROPPED ***");
        end
    end

    always @(posedge dut.clk) begin
        led_val_q <= led_val;
        if (led_val !== led_val_q) begin
            if (seen < NEXP) begin
                if (led_val === expected[seen])
                    $fdisplay(fd, "[%0t] LED step %0d = %0d  OK", $time, seen, led_val);
                else begin
                    $fdisplay(fd, "[%0t] LED step %0d = %0d  EXPECTED %0d  <-- MISMATCH",
                              $time, seen, led_val, expected[seen]);
                    errs++;
                end
            end
            seen++;
        end
    end

    initial begin
        fd = $fopen("top_smoke.log", "w");
        $fdisplay(fd, "=== SoC smoke test: fib_leds through the real srd16_top ===");
        $fdisplay(fd, "Traces every data-memory request: CORE -> DECODE -> MMIO -> GPIO -> pin.");
        $fdisplay(fd, "");
        $display("=== SoC smoke test: fib_leds through the real srd16_top ===");
        repeat (5) @(posedge clk_in);
        rst_n_in = 1'b1;                 // release reset
        $fdisplay(fd, "[%0t] reset released", $time);

        // plenty of time for several LED steps
        repeat (4000) @(posedge dut.clk);

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  LED transitions seen : %0d", seen);
        $fdisplay(fd, "  mismatches           : %0d", errs);
        $fclose(fd);

        $display("");
        $display("=== SUMMARY ===");
        $display("  LED transitions seen : %0d", seen);
        $display("  mismatches           : %0d", errs);
        if (seen == 0)
            $display("  RESULT: FAIL -- LEDs never changed.");
        else if (errs == 0)
            $display("  RESULT: PASS -- the SoC path works end to end.");
        else
            $display("  RESULT: FAIL -- LEDs changed but with wrong values.");
        $display("  full trace written to top_smoke.log");
        $stop;
    end

endmodule
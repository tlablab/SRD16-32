`timescale 1ns/1ps

module framebuffer_tb;
    import gpu_pkg::*;

    localparam int W = FB_W;
    localparam int H = FB_H;

    logic          clk = 1'b0;
    logic          rst_n = 1'b0;

    logic          we = 1'b0;
    logic [XW-1:0] wx = '0;
    logic [YW-1:0] wy = '0;
    logic          wval = 1'b0;

    logic [XW-1:0] rx = '0;
    logic [YW-1:0] ry = '0;
    logic          rpix;
    logic [W-1:0]  rowbuf;

    logic          clr = 1'b0;
    logic          clr_busy;

    always #5 clk = ~clk;

    framebuffer #(.W(W), .H(H)) dut (
        .clk(clk), .rst_n(rst_n),
        .we(we), .wbank(1'b0), .wx(wx), .wy(wy), .wval(wval),
        .rbank(1'b0), .rx(rx), .ry(ry), .rpix(rpix),
        .clr(clr), .clr_busy(clr_busy)
    );

    logic [W-1:0] gold [H];

    int fd;
    int errors = 0;
    int checks = 0;

    task automatic fb_row(input int y, output logic [W-1:0] row);
        for (int c = 0; c < W; c++) begin
            @(negedge clk);
            rx = XW'(c);
            ry = YW'(y);
            @(posedge clk);
            #1;
            row[c] = rpix;
        end
    endtask

    task automatic do_clear(output int cycles);
        @(negedge clk); clr = 1'b1;
        @(negedge clk); clr = 1'b0;
        cycles = 0;
        while (clr_busy) begin
            @(posedge clk);
            cycles++;
        end
        @(negedge clk);
        foreach (gold[r]) gold[r] = '0;
    endtask

    task automatic wr(input int x, input int y, input bit v);
        @(negedge clk);
        we = 1'b1; wx = XW'(x); wy = YW'(y); wval = v;
        @(negedge clk);
        we = 1'b0;
        if (x >= 0 && x < W && y >= 0 && y < H) gold[y][x] = v;
    endtask

    task automatic check_all(input string tag);
        int bad;
        bad = 0;
        for (int r = 0; r < H; r++) begin
            fb_row(r, rowbuf);
            checks++;
            if (rowbuf !== gold[r]) begin
                bad++;
                if (bad <= 4)
                    $fdisplay(fd, "    row %0d: got %h", r, rowbuf);
                if (bad <= 4)
                    $fdisplay(fd, "            exp %h", gold[r]);
            end
        end
        if (bad == 0) begin
            $fdisplay(fd, "  [PASS] %s", tag);
        end else begin
            $fdisplay(fd, "  [FAIL] %s -- %0d of %0d rows wrong", tag, bad, H);
            errors += bad;
        end
    endtask

    task automatic dump_pgm(input string fname);
        int f;
        f = $fopen(fname, "w");
        if (f == 0) begin
            $fdisplay(fd, "  [WARN] could not open %s for writing", fname);
            return;
        end
        $fdisplay(f, "P2");
        $fdisplay(f, "%0d %0d", W, H);
        $fdisplay(f, "255");
        for (int r = 0; r < H; r++) begin
            fb_row(r, rowbuf);
            for (int c = 0; c < W; c++) $fwrite(f, "%0d ", rowbuf[c] ? 255 : 0);
            $fdisplay(f, "");
        end
        $fclose(f);
        $fdisplay(fd, "  wrote %s (%0dx%0d)", fname, W, H);
    endtask

    task automatic dump_ascii();
        string line;
        logic [W-1:0] a, b, o;
        $fdisplay(fd, "");
        $fdisplay(fd, "  pattern (2x downsample, OR of each 2x2 block, '#' = set):");
        for (int r = 0; r < H; r += 2) begin
            fb_row(r, a);
            if (r + 1 < H) fb_row(r + 1, b);
            else           b = '0;
            o = a | b;
            line = "    ";
            for (int c = 0; c < W; c += 2)
                line = {line, (o[c] | ((c + 1 < W) ? o[c+1] : 1'b0)) ? "#" : "."};
            $fdisplay(fd, "%s", line);
        end
        $fdisplay(fd, "");
    endtask

    int clr_cycles;

    initial begin
        fd = $fopen("fb_tb.log", "w");
        $fdisplay(fd, "=== framebuffer_tb: %0dx%0d, 1bpp ===", W, H);
        $fdisplay(fd, "");

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: whole-buffer clear");
        do_clear(clr_cycles);
        $fdisplay(fd, "  clr_busy high for %0d cycles (expect ~%0d, one per pixel)",
                  clr_cycles, W*H);
        if (clr_cycles < W*H || clr_cycles > W*H + 2) begin
            $fdisplay(fd, "  [FAIL] clear duration out of range");
            errors++;
        end
        check_all("all pixels zero after clear");

        $fdisplay(fd, "T2: single pixel set");
        wr(5, 3, 1'b1);
        check_all("one pixel at (5,3)");

        $fdisplay(fd, "T3: write 0 clears a set pixel");
        wr(5, 3, 1'b0);
        check_all("pixel (5,3) cleared");

        $fdisplay(fd, "T4: all four corners");
        wr(0,     0,     1'b1);
        wr(W-1,   0,     1'b1);
        wr(0,     H-1,   1'b1);
        wr(W-1,   H-1,   1'b1);
        check_all("corners set");

        $fdisplay(fd, "T5: out-of-range writes ignored");
        wr(W,     0,     1'b1); 
        wr(0,     H,     1'b1);
        wr(W+50,  H+20,  1'b1);
        check_all("buffer unchanged by out-of-range writes");

        $fdisplay(fd, "T6: write during clear is ignored");
        @(negedge clk); clr = 1'b1;
        @(negedge clk); clr = 1'b0;
        @(negedge clk);
        we = 1'b1; wx = XW'(20); wy = YW'(10); wval = 1'b1;
        @(negedge clk);
        we = 1'b0;
        while (clr_busy) @(posedge clk);
        @(negedge clk);
        foreach (gold[r]) gold[r] = '0;
        check_all("buffer empty -- write during clear dropped");

        $fdisplay(fd, "T7: test pattern");

        // border
        for (int c = 0; c < W; c++) begin
            wr(c, 0,   1'b1);
            wr(c, H-1, 1'b1);
        end
        for (int r = 0; r < H; r++) begin
            wr(0,   r, 1'b1);
            wr(W-1, r, 1'b1);
        end

        for (int c = 0; c < W; c++) wr(c, (c * H) / W, 1'b1);

        for (int r = 4; r < 12; r++)
            for (int c = 10; c < 18; c++) wr(c, r, 1'b1);

        check_all("pattern matches golden model");
        dump_pgm("fb_pattern.pgm");
        dump_ascii();

        $fdisplay(fd, "T8: clear returns to empty");
        do_clear(clr_cycles);
        check_all("all pixels zero after second clear");

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  row comparisons : %0d", checks);
        $fdisplay(fd, "  errors          : %0d", errors);
        $fdisplay(fd, "  RESULT: %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== framebuffer_tb ===");
        $display("  row comparisons : %0d", checks);
        $display("  errors          : %0d", errors);
        $display("  RESULT: %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote fb_tb.log and fb_pattern.pgm");
        $display("");
        $stop;
    end

endmodule
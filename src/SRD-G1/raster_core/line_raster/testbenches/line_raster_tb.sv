`timescale 1ns/1ps

module line_raster_tb;
    import gpu_pkg::*;

    localparam int W = FB_W;
    localparam int H = FB_H;

    localparam int RAY_X [16] = '{124, 119, 106, 87, 64, 41, 22, 9, 4, 9, 22, 41, 64, 87, 106, 119};
    localparam int RAY_Y [16] = '{32, 43, 52, 58, 60, 58, 52, 43, 32, 21, 12, 6, 4, 6, 12, 21};

    logic      clk = 1'b0;
    logic      rst_n = 1'b0;

    logic      start = 1'b0;
    vertex_t   v0, v1;

    fragment_t frag;
    logic      frag_valid;
    logic      frag_ready = 1'b1;
    logic      busy, done;

    always #5 clk = ~clk;

    line_raster dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start),
        .v0         (v0),
        .v1         (v1),
        .frag       (frag),
        .frag_valid (frag_valid),
        .frag_ready (frag_ready),
        .busy       (busy),
        .done       (done)
    );

    int fd;
    int errors = 0;
    int cases  = 0;

    function automatic int iabs(input int v); return (v < 0) ? -v : v; endfunction
    function automatic int imax(input int a, input int b); return (a > b) ? a : b; endfunction

    fragment_t fq [$];
    int        done_pulses = 0;
    int        ready_mode  = 0;  // 0 = always ready, 1 = random stalls, 2 = toggle

    always @(negedge clk) begin
        case (ready_mode)
            1:       frag_ready <= ($urandom_range(0, 3) != 0);
            2:       frag_ready <= ~frag_ready;
            default: frag_ready <= 1'b1;
        endcase
    end

    always @(posedge clk) begin
        if (rst_n && frag_valid && frag_ready) fq.push_back(frag);
        if (rst_n && done)                     done_pulses++;
    end

    logic [W-1:0] img [H];

    task automatic img_clear();
        foreach (img[r]) img[r] = '0;
    endtask

    task automatic img_paint();
        foreach (fq[i])
            if (fq[i].x < XW'(W) && fq[i].y < YW'(H))
                img[fq[i].y[$clog2(H)-1:0]][fq[i].x[$clog2(W)-1:0]] = 1'b1;
    endtask

    task automatic dump_pgm(input string fname);
        int f;
        f = $fopen(fname, "w");
        if (f == 0) begin
            $fdisplay(fd, "  [WARN] cannot open %s", fname);
            return;
        end
        $fdisplay(f, "P2");
        $fdisplay(f, "%0d %0d", W, H);
        $fdisplay(f, "255");
        for (int r = 0; r < H; r++) begin
            for (int c = 0; c < W; c++) $fwrite(f, "%0d ", img[r][c] ? 255 : 0);
            $fdisplay(f, "");
        end
        $fclose(f);
        $fdisplay(fd, "  wrote %s", fname);
    endtask

    task automatic dump_ascii();
        string line;
        $fdisplay(fd, "");
        $fdisplay(fd, "  starburst (2x downsample, OR of each 2x2 block):");
        for (int r = 0; r < H; r += 2) begin
            line = "    ";
            for (int c = 0; c < W; c += 2)
                line = {line, (img[r][c] | img[r][c+1] |
                               img[r+1][c] | img[r+1][c+1]) ? "#" : "."};
            $fdisplay(fd, "%s", line);
        end
        $fdisplay(fd, "");
    endtask

    task automatic run_line(input int ax, input int ay, input int bx, input int by);
        int guard, d0;
        fq.delete();
        d0 = done_pulses;
        @(negedge clk);
        v0.x = CW'(ax); v0.y = CW'(ay);
        v1.x = CW'(bx); v1.y = CW'(by);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        guard = 0;
        while (busy && guard < 50000) begin
            @(posedge clk);
            guard++;
        end
        if (guard >= 50000) begin
            $fdisplay(fd, "  [FAIL] timeout -- busy never dropped");
            errors++;
        end
        @(negedge clk);
        if (done_pulses != d0 + 1) begin
            $fdisplay(fd, "  [FAIL] done pulsed %0d times, expected 1",
                      done_pulses - d0);
            errors++;
        end
    endtask

    task automatic check_line(input string tag,
                              input int ax, input int ay,
                              input int bx, input int by);
        int      n, exp_n, bad;
        int      ddx, ddy, sxx, syy;
        longint  xprod, lhs, rhs;
        int      px, py, qx, qy;

        cases++;
        bad = 0;
        n   = fq.size();
        ddx = bx - ax;
        ddy = by - ay;
        exp_n = imax(iabs(ddx), iabs(ddy)) + 1;

        if (n != exp_n) begin
            $fdisplay(fd, "  [FAIL] %s: %0d fragments, expected %0d", tag, n, exp_n);
            bad++;
        end

        if (n > 0) begin
            if (fq[0].x !== XW'(ax) || fq[0].y !== YW'(ay)) begin
                $fdisplay(fd, "  [FAIL] %s: starts at (%0d,%0d), expected (%0d,%0d)",
                          tag, fq[0].x, fq[0].y, ax, ay);
                bad++;
            end
            if (fq[n-1].x !== XW'(bx) || fq[n-1].y !== YW'(by)) begin
                $fdisplay(fd, "  [FAIL] %s: ends at (%0d,%0d), expected (%0d,%0d)",
                          tag, fq[n-1].x, fq[n-1].y, bx, by);
                bad++;
            end

            for (int i = 0; i < n; i++) begin
                px = int'(fq[i].x);
                py = int'(fq[i].y);

                if (i > 0) begin
                    qx = int'(fq[i-1].x);
                    qy = int'(fq[i-1].y);
                    sxx = px - qx;
                    syy = py - qy;
                    if (iabs(sxx) > 1 || iabs(syy) > 1 || (sxx == 0 && syy == 0)) begin
                        if (bad < 6)
                            $fdisplay(fd, "  [FAIL] %s: bad step %0d -> (%0d,%0d) from (%0d,%0d)",
                                      tag, i, px, py, qx, qy);
                        bad++;
                    end
                end

                xprod = longint'(ddx) * longint'(ay - py)
                      - longint'(ax - px) * longint'(ddy);
                lhs = 4 * xprod * xprod;
                rhs = longint'(ddx) * longint'(ddx) + longint'(ddy) * longint'(ddy);
                if (rhs != 0 && lhs > rhs) begin
                    if (bad < 6)
                        $fdisplay(fd, "  [FAIL] %s: pixel %0d (%0d,%0d) off the line",
                                  tag, i, px, py);
                    bad++;
                end
            end

            for (int i = 0; i < n; i++)
                for (int j = i+1; j < n; j++)
                    if (fq[i] === fq[j]) begin
                        if (bad < 6)
                            $fdisplay(fd, "  [FAIL] %s: pixel (%0d,%0d) emitted twice",
                                      tag, fq[i].x, fq[i].y);
                        bad++;
                    end
        end

        if (bad == 0) $fdisplay(fd, "  [PASS] %-22s %0d fragments", tag, n);
        else          errors += bad;
    endtask

    task automatic check_backpressure(input string tag,
                                      input int ax, input int ay,
                                      input int bx, input int by);
        fragment_t clean [$];
        int mism;

        ready_mode = 0;
        run_line(ax, ay, bx, by);
        clean = fq;

        ready_mode = 1;
        run_line(ax, ay, bx, by);

        mism = 0;
        if (fq.size() != clean.size()) begin
            $fdisplay(fd, "  [FAIL] %s: %0d fragments with stalls, %0d without",
                      tag, fq.size(), clean.size());
            mism++;
        end else begin
            foreach (fq[i])
                if (fq[i] !== clean[i]) begin
                    if (mism < 4)
                        $fdisplay(fd, "  [FAIL] %s: fragment %0d differs under backpressure",
                                  tag, i);
                    mism++;
                end
        end
        ready_mode = 0;
        cases++;
        if (mism == 0) $fdisplay(fd, "  [PASS] %-22s identical under stalls", tag);
        else           errors += mism;
    endtask

    initial begin
        fd = $fopen("line_tb.log", "w");
        $fdisplay(fd, "=== line_raster_tb ===");
        $fdisplay(fd, "");

        img_clear();
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: eight octants");
        run_line(10, 10, 90, 34); check_line("shallow +x +y", 10, 10, 90, 34);
        run_line(10, 10, 34, 60); check_line("steep   +x +y", 10, 10, 34, 60);
        run_line(90, 10, 10, 34); check_line("shallow -x +y", 90, 10, 10, 34);
        run_line(34, 10, 10, 60); check_line("steep   -x +y", 34, 10, 10, 60);
        run_line(10, 60, 90, 36); check_line("shallow +x -y", 10, 60, 90, 36);
        run_line(10, 60, 34, 10); check_line("steep   +x -y", 10, 60, 34, 10);
        run_line(90, 60, 10, 36); check_line("shallow -x -y", 90, 60, 10, 36);
        run_line(34, 60, 10, 10); check_line("steep   -x -y", 34, 60, 10, 10);

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: axis-aligned and degenerate");
        run_line(5, 20, 100, 20); check_line("horizontal",     5, 20, 100, 20);
        run_line(20, 2, 20,  60); check_line("vertical",      20,  2,  20, 60);
        run_line(0, 0,  50,  50); check_line("exact 45 deg",   0,  0,  50, 50);
        run_line(50, 50, 0,  0);  check_line("reverse 45 deg", 50, 50,  0,  0);
        run_line(40, 30, 41, 30); check_line("two pixels",     40, 30, 41, 30);
        run_line(40, 30, 40, 30); check_line("zero length",    40, 30, 40, 30);

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: backpressure (frag_ready randomly deasserted)");
        check_backpressure("shallow line",  10, 10, 90, 34);
        check_backpressure("steep line",    10, 10, 34, 60);
        check_backpressure("horizontal",     5, 20, 100, 20);
        check_backpressure("zero length",   40, 30, 40, 30);

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: consecutive lines without idle gap");
        run_line(2, 2, 60, 20);  check_line("first",  2, 2, 60, 20);
        run_line(60, 20, 2, 40); check_line("second", 60, 20, 2, 40);

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: starburst (16 rays, 22.5 deg apart)");
        img_clear();
        for (int k = 0; k < 16; k++) begin
            run_line(W/2, H/2, RAY_X[k], RAY_Y[k]);
            check_line($sformatf("ray %0d", k), W/2, H/2, RAY_X[k], RAY_Y[k]);
            img_paint();
        end
        dump_pgm("line_pattern.pgm");
        dump_ascii();

        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  cases  : %0d", cases);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== line_raster_tb ===");
        $display("  cases  : %0d", cases);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote line_tb.log and line_pattern.pgm");
        $display("");
        $stop;
    end

endmodule
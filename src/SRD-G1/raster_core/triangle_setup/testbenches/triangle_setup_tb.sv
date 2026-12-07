`timescale 1ns/1ps

module triangle_setup_tb;
    import gpu_pkg::*;

    localparam int W = FB_W;
    localparam int H = FB_H;

    logic       clk = 1'b0;
    logic       rst_n = 1'b0;
    logic       start = 1'b0;
    vertex_t    v0, v1, v2;
    tri_setup_t setup;
    logic       setup_valid;

    always #5 clk = ~clk;

    triangle_setup dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .v0(v0), .v1(v1), .v2(v2),
        .setup(setup), .setup_valid(setup_valid)
    );

    int fd;
    int errors = 0;
    int cases  = 0;

    logic [W-1:0] img [H];

    function automatic int imin(input int a, input int b); return (a < b) ? a : b; endfunction
    function automatic int imax(input int a, input int b); return (a > b) ? a : b; endfunction
    function automatic int clampi(input int v, input int lo, input int hi);
        return (v < lo) ? lo : ((v > hi) ? hi : v);
    endfunction

    function automatic bit ref_inside(input int ax, ay, bx, by, cx, cy, px, py);
        longint w0, w1, w2;
        w0 = longint'(bx-ax)*longint'(py-ay) - longint'(by-ay)*longint'(px-ax);
        w1 = longint'(cx-bx)*longint'(py-by) - longint'(cy-by)*longint'(px-bx);
        w2 = longint'(ax-cx)*longint'(py-cy) - longint'(ay-cy)*longint'(px-cx);
        return ((w0 >= 0) && (w1 >= 0) && (w2 >= 0))
            || ((w0 <= 0) && (w1 <= 0) && (w2 <= 0));
    endfunction

    function automatic longint tri_area2(input int ax, ay, bx, by, cx, cy);
        return longint'(bx-ax)*longint'(cy-ay) - longint'(by-ay)*longint'(cx-ax);
    endfunction

    task automatic run_tri(input int ax, ay, bx, by, cx, cy);
        @(negedge clk);
        v0.x = CW'(ax); v0.y = CW'(ay);
        v1.x = CW'(bx); v1.y = CW'(by);
        v2.x = CW'(cx); v2.y = CW'(cy);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        begin
            int guard;
            guard = 0;
            while (!setup_valid && guard < 64) begin
                @(negedge clk);
                guard++;
            end
            if (!setup_valid) begin
                $fdisplay(fd, "  [FAIL] setup_valid never asserted");
                errors++;
            end
        end
    endtask

    task automatic check_tri(input string tag,
                             input int ax, ay, bx, by, cx, cy,
                             input bit expect_empty,
                             input bit paint);
        int  exp_min_x, exp_max_x, exp_min_y, exp_max_y;
        int  bad, n_dut, n_ref;
        longint area2, e;
        bit  dut_in, ref_in;

        cases++;
        bad = 0;
        area2 = tri_area2(ax,ay,bx,by,cx,cy);

        exp_min_x = clampi(imin(ax, imin(bx, cx)), 0, W-1);
        exp_max_x = clampi(imax(ax, imax(bx, cx)), 0, W-1);
        exp_min_y = clampi(imin(ay, imin(by, cy)), 0, H-1);
        exp_max_y = clampi(imax(ay, imax(by, cy)), 0, H-1);

        if (!setup.empty) begin
            if (int'(setup.min_x) != exp_min_x || int'(setup.max_x) != exp_max_x ||
                int'(setup.min_y) != exp_min_y || int'(setup.max_y) != exp_max_y) begin
                $fdisplay(fd, "  [FAIL] %s: bbox (%0d..%0d, %0d..%0d), expected (%0d..%0d, %0d..%0d)",
                          tag, setup.min_x, setup.max_x, setup.min_y, setup.max_y,
                          exp_min_x, exp_max_x, exp_min_y, exp_max_y);
                bad++;
            end
        end

        if (expect_empty && !setup.empty) begin
            $fdisplay(fd, "  [FAIL] %s: empty not set (area2=%0d)", tag, area2);
            bad++;
        end
        if (!expect_empty && setup.empty) begin
            $fdisplay(fd, "  [FAIL] %s: empty set on a real triangle", tag);
            bad++;
        end

        if (!setup.empty) begin
            n_dut = 0; n_ref = 0;
            for (int py = int'(setup.min_y); py <= int'(setup.max_y); py++) begin
                for (int px = int'(setup.min_x); px <= int'(setup.max_x); px++) begin
                    dut_in = 1'b1;
                    for (int i = 0; i < 3; i++) begin
                        e = longint'(setup.e0[i])
                          + longint'(setup.a[i]) * longint'(px - int'(setup.min_x))
                          + longint'(setup.b[i]) * longint'(py - int'(setup.min_y));
                        if (e < 0) dut_in = 1'b0;
                    end
                    ref_in = ref_inside(ax,ay,bx,by,cx,cy,px,py);
                    if (dut_in) n_dut++;
                    if (ref_in) n_ref++;
                    if (dut_in !== ref_in) begin
                        if (bad < 5)
                            $fdisplay(fd, "  [FAIL] %s: pixel (%0d,%0d) dut=%0d ref=%0d",
                                      tag, px, py, dut_in, ref_in);
                        bad++;
                    end
                    if (paint && dut_in && px < W && py < H) img[py][px] = 1'b1;
                end
            end
            if (bad == 0)
                $fdisplay(fd, "  [PASS] %-24s %0d px covered (bbox %0dx%0d)",
                          tag, n_dut,
                          int'(setup.max_x)-int'(setup.min_x)+1,
                          int'(setup.max_y)-int'(setup.min_y)+1);
        end else begin
            if (bad == 0) $fdisplay(fd, "  [PASS] %-24s empty, skipped", tag);
        end

        errors += bad;
    endtask

    task automatic dump_pgm(input string fname);
        int f;
        f = $fopen(fname, "w");
        if (f == 0) return;
        $fdisplay(f, "P2"); $fdisplay(f, "%0d %0d", W, H); $fdisplay(f, "255");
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
        $fdisplay(fd, "  coverage (2x downsample):");
        for (int r = 0; r < H; r += 2) begin
            line = "    ";
            for (int c = 0; c < W; c += 2)
                line = {line, (img[r][c] | img[r][c+1] |
                               img[r+1][c] | img[r+1][c+1]) ? "#" : "."};
            $fdisplay(fd, "%s", line);
        end
        $fdisplay(fd, "");
    endtask

    initial begin
        fd = $fopen("tri_setup_tb.log", "w");
        $fdisplay(fd, "=== triangle_setup_tb ===");
        $fdisplay(fd, "");
        foreach (img[r]) img[r] = '0;

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: counter-clockwise triangles");
        run_tri(10,  8,  60, 20,  25, 50);
        check_tri("ccw general", 10,8, 60,20, 25,50, 1'b0, 1'b1);
        run_tri(70, 10, 120, 12,  95, 40);
        check_tri("ccw wide",   70,10, 120,12, 95,40, 1'b0, 1'b1);

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: clockwise (v1/v2 swapped) -- must cover the same pixels");
        run_tri(10,  8,  25, 50,  60, 20);
        check_tri("cw general",  10,8, 25,50, 60,20, 1'b0, 1'b0);
        run_tri(70, 10,  95, 40, 120, 12);
        check_tri("cw wide",     70,10, 95,40, 120,12, 1'b0, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: awkward shapes");
        run_tri(5, 55, 60, 55, 5, 62);
        check_tri("right angle",     5,55, 60,55, 5,62, 1'b0, 1'b1);
        run_tri(70, 50, 125, 52, 72, 53);
        check_tri("thin sliver",     70,50, 125,52, 72,53, 1'b0, 1'b1);
        run_tri(0, 0, W-1, 0, 0, H-1);
        check_tri("screen corner",   0,0, W-1,0, 0,H-1, 1'b0, 1'b0);
        run_tri(100, 58, 101, 59, 102, 58);
        check_tri("tiny 3px",        100,58, 101,59, 102,58, 1'b0, 1'b1);

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: bbox clamped to the screen");
        run_tri(-30, -20, 40, 10, -10, 45);
        check_tri("hangs off top-left",  -30,-20, 40,10, -10,45, 1'b0, 1'b0);
        run_tri(100, 40, 200, 50, 110, 90);
        check_tri("hangs off bot-right", 100,40, 200,50, 110,90, 1'b0, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: degenerate triangles (expect empty)");
        run_tri(10, 10, 20, 20, 30, 30);
        check_tri("collinear",       10,10, 20,20, 30,30, 1'b1, 1'b0);
        run_tri(15, 15, 15, 15, 15, 15);
        check_tri("all same point",  15,15, 15,15, 15,15, 1'b1, 1'b0);
        run_tri(0, 0, 50, 0, 100, 0);
        check_tri("horizontal line", 0,0, 50,0, 100,0, 1'b1, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T6: consecutive setups");
        run_tri(20, 20, 45, 22, 30, 44);
        check_tri("first",  20,20, 45,22, 30,44, 1'b0, 1'b0);
        run_tri(80, 20, 110, 25, 90, 45);
        check_tri("second", 80,20, 110,25, 90,45, 1'b0, 1'b0);

        dump_pgm("tri_setup.pgm");
        dump_ascii();

        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  cases  : %0d", cases);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== triangle_setup_tb ===");
        $display("  cases  : %0d", cases);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote tri_setup_tb.log and tri_setup.pgm");
        $display("");
        $stop;
    end

endmodule
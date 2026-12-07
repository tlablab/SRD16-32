`timescale 1ns/1ps

module triangle_raster_tb;
    import gpu_pkg::*;

    localparam int W = FB_W;
    localparam int H = FB_H;

    logic       clk = 1'b0;
    logic       rst_n = 1'b0;
    logic       start = 1'b0;
    tri_setup_t setup;

    fragment_t  frag;
    logic       frag_valid;
    logic       frag_ready = 1'b1;
    logic       busy, done;

    always #5 clk = ~clk;

    triangle_raster dut (
        .clk(clk), .rst_n(rst_n),
        .start(start), .setup(setup),
        .frag(frag), .frag_valid(frag_valid), .frag_ready(frag_ready),
        .busy(busy), .done(done)
    );

    int fd;
    int errors = 0;
    int cases  = 0;

    logic [W-1:0] img [H];
    logic [W-1:0] got [H];

    function automatic int imin(input int a, input int b); return (a<b)?a:b; endfunction
    function automatic int imax(input int a, input int b); return (a>b)?a:b; endfunction
    function automatic int clampi(input int v, input int lo, input int hi);
        return (v < lo) ? lo : ((v > hi) ? hi : v);
    endfunction

    function automatic bit ref_inside(input int ax,ay,bx,by,cx,cy,px,py);
        longint w0, w1, w2;
        w0 = longint'(bx-ax)*longint'(py-ay) - longint'(by-ay)*longint'(px-ax);
        w1 = longint'(cx-bx)*longint'(py-by) - longint'(cy-by)*longint'(px-bx);
        w2 = longint'(ax-cx)*longint'(py-cy) - longint'(ay-cy)*longint'(px-cx);
        return ((w0>=0)&&(w1>=0)&&(w2>=0)) || ((w0<=0)&&(w1<=0)&&(w2<=0));
    endfunction

    function automatic tri_setup_t make_setup(input int ax,ay,bx,by,cx,cy);
        tri_setup_t s;
        longint a_c [3], b_c [3], c_c [3], area;
        int lo_x, hi_x, lo_y, hi_y, cx0, cx1, cy0, cy1;
        bit cw, off;

        a_c[0] = ay-by;  b_c[0] = bx-ax;  c_c[0] = longint'(by-ay)*ax - longint'(bx-ax)*ay;
        a_c[1] = by-cy;  b_c[1] = cx-bx;  c_c[1] = longint'(cy-by)*bx - longint'(cx-bx)*by;
        a_c[2] = cy-ay;  b_c[2] = ax-cx;  c_c[2] = longint'(ay-cy)*cx - longint'(ax-cx)*cy;

        area = longint'(bx-ax)*longint'(cy-ay) - longint'(by-ay)*longint'(cx-ax);
        cw   = (area < 0);
        if (cw)
            for (int i = 0; i < 3; i++) begin
                a_c[i] = -a_c[i]; b_c[i] = -b_c[i]; c_c[i] = -c_c[i];
            end

        lo_x = imin(ax, imin(bx, cx));  hi_x = imax(ax, imax(bx, cx));
        lo_y = imin(ay, imin(by, cy));  hi_y = imax(ay, imax(by, cy));
        off  = (hi_x < 0) || (lo_x > W-1) || (hi_y < 0) || (lo_y > H-1);

        cx0 = clampi(lo_x, 0, W-1);  cx1 = clampi(hi_x, 0, W-1);
        cy0 = clampi(lo_y, 0, H-1);  cy1 = clampi(hi_y, 0, H-1);

        for (int i = 0; i < 3; i++) begin
            s.a[i]  = EW'(a_c[i]);
            s.b[i]  = EW'(b_c[i]);
            s.e0[i] = EW'(a_c[i]*cx0 + b_c[i]*cy0 + c_c[i]);
        end
        s.min_x = XW'(cx0);  s.max_x = XW'(cx1);
        s.min_y = YW'(cy0);  s.max_y = YW'(cy1);
        s.empty = (area == 0) || off;
        return s;
    endfunction

    fragment_t fq [$];
    int        done_pulses = 0;
    int        ready_mode  = 0;

    always @(negedge clk) begin
        case (ready_mode)
            1:       frag_ready <= ($urandom_range(0,3) != 0);
            default: frag_ready <= 1'b1;
        endcase
    end

    always @(posedge clk) begin
        if (rst_n && frag_valid && frag_ready) fq.push_back(frag);
        if (rst_n && done)                     done_pulses++;
    end

    task automatic run_setup(input tri_setup_t s);
        int guard, d0;
        fq.delete();
        d0 = done_pulses;
        @(negedge clk);
        setup = s;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        guard = 0;
        while (busy && guard < 200000) begin
            @(posedge clk);
            guard++;
        end
        if (guard >= 200000) begin
            $fdisplay(fd, "  [FAIL] timeout -- busy never dropped");
            errors++;
        end
        @(negedge clk);
        if (done_pulses != d0 + 1) begin
            $fdisplay(fd, "  [FAIL] done pulsed %0d times, expected 1", done_pulses - d0);
            errors++;
        end
    endtask

    task automatic check_cov(input string tag,
                             input int ax,ay,bx,by,cx,cy,
                             input bit paint);
        int bad, n_ref, n_got, popcnt;
        int x0, x1, y0, y1;
        bit r;

        cases++;
        bad = 0;
        foreach (got[i]) got[i] = '0;

        x0 = int'(setup.min_x); x1 = int'(setup.max_x);
        y0 = int'(setup.min_y); y1 = int'(setup.max_y);

        foreach (fq[i]) begin
            int fx, fy;
            fx = int'(fq[i].x); fy = int'(fq[i].y);
            if (fx < x0 || fx > x1 || fy < y0 || fy > y1) begin
                if (bad < 5)
                    $fdisplay(fd, "  [FAIL] %s: fragment (%0d,%0d) outside bbox (%0d..%0d, %0d..%0d)",
                              tag, fx, fy, x0, x1, y0, y1);
                bad++;
            end else begin
                got[fy][fx] = 1'b1;
            end
        end

        popcnt = 0;
        for (int r2 = 0; r2 < H; r2++)
            for (int c2 = 0; c2 < W; c2++)
                if (got[r2][c2]) popcnt++;
        n_got = fq.size();
        if (n_got != popcnt) begin
            $fdisplay(fd, "  [FAIL] %s: %0d fragments but only %0d distinct pixels (duplicates)",
                      tag, n_got, popcnt);
            bad++;
        end

        n_ref = 0;
        if (!setup.empty) begin
            for (int py = y0; py <= y1; py++) begin
                for (int px = x0; px <= x1; px++) begin
                    r = ref_inside(ax,ay,bx,by,cx,cy,px,py);
                    if (r) n_ref++;
                    if (r !== got[py][px]) begin
                        if (bad < 5)
                            $fdisplay(fd, "  [FAIL] %s: pixel (%0d,%0d) ref=%0d dut=%0d",
                                      tag, px, py, r, got[py][px]);
                        bad++;
                    end
                end
            end
        end else begin
            if (n_got != 0) begin
                $fdisplay(fd, "  [FAIL] %s: empty setup emitted %0d fragments", tag, n_got);
                bad++;
            end
        end

        if (paint)
            for (int py = 0; py < H; py++) img[py] = img[py] | got[py];

        if (bad == 0)
            $fdisplay(fd, "  [PASS] %-22s %0d fragments (%0d expected)", tag, n_got, n_ref);
        else
            errors += bad;
    endtask

    task automatic check_backpressure(input string tag, input int ax,ay,bx,by,cx,cy);
        fragment_t clean [$];
        tri_setup_t s;
        int mism;
        s = make_setup(ax,ay,bx,by,cx,cy);

        ready_mode = 0; run_setup(s); clean = fq;
        ready_mode = 1; run_setup(s);
        ready_mode = 0;

        mism = 0;
        if (fq.size() != clean.size()) begin
            $fdisplay(fd, "  [FAIL] %s: %0d fragments with stalls, %0d without",
                      tag, fq.size(), clean.size());
            mism++;
        end else begin
            foreach (fq[i])
                if (fq[i] !== clean[i]) begin
                    if (mism < 4)
                        $fdisplay(fd, "  [FAIL] %s: fragment %0d differs under backpressure", tag, i);
                    mism++;
                end
        end
        cases++;
        if (mism == 0) $fdisplay(fd, "  [PASS] %-22s identical under stalls", tag);
        else           errors += mism;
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
                line = {line, (img[r][c]|img[r][c+1]|img[r+1][c]|img[r+1][c+1]) ? "#" : "."};
            $fdisplay(fd, "%s", line);
        end
        $fdisplay(fd, "");
    endtask

    task automatic do_tri(input string tag, input int ax,ay,bx,by,cx,cy, input bit paint);
        run_setup(make_setup(ax,ay,bx,by,cx,cy));
        check_cov(tag, ax,ay,bx,by,cx,cy, paint);
    endtask

    initial begin
        fd = $fopen("tri_raster_tb.log", "w");
        $fdisplay(fd, "=== triangle_raster_tb ===");
        $fdisplay(fd, "");
        foreach (img[r]) img[r] = '0;

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: ordinary triangles");
        do_tri("ccw general",  10,8,  60,20, 25,50, 1'b1);
        do_tri("ccw wide",     70,10, 120,12, 95,40, 1'b1);

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: clockwise -- same coverage");
        do_tri("cw general",   10,8,  25,50, 60,20, 1'b0);
        do_tri("cw wide",      70,10, 95,40, 120,12, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: awkward shapes");
        do_tri("right angle",  5,55,  60,55, 5,62,  1'b1);
        do_tri("thin sliver",  70,50, 125,52, 72,53, 1'b1);
        do_tri("tiny 3px",     100,58, 101,59, 102,58, 1'b1);
        do_tri("single row",   20,45, 50,45, 35,45,  1'b0);   // zero area, empty
        do_tri("screen fill",  0,0,   W-1,0, 0,H-1,  1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: clipped to the screen");
        do_tri("off top-left",  -30,-20, 40,10, -10,45, 1'b0);
        do_tri("off bot-right", 100,40, 200,50, 110,90, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: empty setups emit nothing");
        do_tri("collinear",     10,10, 20,20, 30,30, 1'b0);
        do_tri("fully off",     200,80, 300,90, 250,100, 1'b0);

        $fdisplay(fd, "");
        $fdisplay(fd, "T6: backpressure");
        check_backpressure("ccw general", 10,8, 60,20, 25,50);
        check_backpressure("thin sliver", 70,50, 125,52, 72,53);
        check_backpressure("tiny 3px",    100,58, 101,59, 102,58);

        $fdisplay(fd, "");
        $fdisplay(fd, "T7: consecutive triangles");
        do_tri("first",  20,20, 45,22, 30,44, 1'b0);
        do_tri("second", 80,20, 110,25, 90,45, 1'b0);

        dump_pgm("tri_raster.pgm");
        dump_ascii();

        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  cases  : %0d", cases);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== triangle_raster_tb ===");
        $display("  cases  : %0d", cases);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote tri_raster_tb.log and tri_raster.pgm");
        $display("");
        $stop;
    end

endmodule
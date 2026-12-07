`timescale 1ns/1ps

module raster_core_tb;
    import gpu_pkg::*;

    localparam int W = FB_W;
    localparam int H = FB_H;

    logic         clk = 1'b0;
    logic         rst_n = 1'b0;
    logic         run = 1'b0;
    logic         idle, unsupported;
    logic [15:0]  cmd_addr;
    logic         cmd_re;
    logic [31:0]  cmd_data;
    logic         clr = 1'b0;
    logic         clr_busy;
    logic [XW-1:0] rx = '0;
    logic [YW-1:0] ry = '0;
    logic          rpix;

    always #5 clk = ~clk;

    raster_core #(.W(W), .H(H)) dut (
        .clk(clk), .rst_n(rst_n),
        .run(run), .idle(idle), .unsupported(unsupported),
        .cmd_addr(cmd_addr), .cmd_re(cmd_re), .cmd_data(cmd_data),
        .clr(clr), .clr_busy(clr_busy), .wbank(1'b0), .rbank(1'b0),
        .rx(rx), .ry(ry), .rpix(rpix)
    );

    logic [31:0] cmem [0:1023];
    always @(posedge clk) begin
        if (cmd_re) cmd_data <= cmem[cmd_addr[9:0]];
    end

    int fd;
    int errors = 0;
    int scenes = 0;

    logic [W-1:0] exp [H];
    int wp;

    task automatic scene_reset();
        wp = 0;
        foreach (exp[r]) exp[r] = '0;
        for (int i = 0; i < 1024; i++) cmem[i] = 32'h0;
    endtask

    function automatic logic [31:0] pack_vertex(input int x, input int y);
        return {{(32-2*CW){1'b0}}, y[CW-1:0], x[CW-1:0]};
    endfunction

    task automatic plot(input int x, input int y);
        if (x >= 0 && x < W && y >= 0 && y < H) exp[y][x] = 1'b1;
    endtask

    task automatic ref_line(input int x0, y0, x1, y1);
        int dx, dy, sx, sy, err, e2, x, y, guard;
        dx = (x1 > x0) ? (x1-x0) : (x0-x1);
        dy = (y1 > y0) ? -(y1-y0) : -(y0-y1);
        sx = (x0 < x1) ? 1 : -1;
        sy = (y0 < y1) ? 1 : -1;
        err = dx + dy;
        x = x0; y = y0; guard = 0;
        forever begin
            plot(x, y);
            if (x == x1 && y == y1) break;
            e2 = 2*err;
            if (e2 >= dy) begin err += dy; x += sx; end
            if (e2 <= dx) begin err += dx; y += sy; end
            if (++guard > 4000) break;
        end
    endtask

    task automatic ref_tri(input int ax, ay, bx, by, cx, cy);
        longint w0, w1, w2, area2;
        int lo_x, hi_x, lo_y, hi_y;
        area2 = longint'(bx-ax)*longint'(cy-ay) - longint'(by-ay)*longint'(cx-ax);
        if (area2 == 0) return;
        lo_x = ax; if (bx < lo_x) lo_x = bx; if (cx < lo_x) lo_x = cx;
        hi_x = ax; if (bx > hi_x) hi_x = bx; if (cx > hi_x) hi_x = cx;
        lo_y = ay; if (by < lo_y) lo_y = by; if (cy < lo_y) lo_y = cy;
        hi_y = ay; if (by > hi_y) hi_y = by; if (cy > hi_y) hi_y = cy;
        if (lo_x < 0) lo_x = 0;   if (hi_x > W-1) hi_x = W-1;
        if (lo_y < 0) lo_y = 0;   if (hi_y > H-1) hi_y = H-1;
        for (int py = lo_y; py <= hi_y; py++)
            for (int px = lo_x; px <= hi_x; px++) begin
                w0 = longint'(bx-ax)*longint'(py-ay) - longint'(by-ay)*longint'(px-ax);
                w1 = longint'(cx-bx)*longint'(py-by) - longint'(cy-by)*longint'(px-bx);
                w2 = longint'(ax-cx)*longint'(py-cy) - longint'(ay-cy)*longint'(px-cx);
                if (((w0 >= 0) && (w1 >= 0) && (w2 >= 0)) ||
                    ((w0 <= 0) && (w1 <= 0) && (w2 <= 0)))
                    plot(px, py);
            end
    endtask

    task automatic add_line(input int ax, ay, bx, by);
        cmem[wp++] = {28'h0, CMD_LINE};
        cmem[wp++] = pack_vertex(ax, ay);
        cmem[wp++] = pack_vertex(bx, by);
        ref_line(ax, ay, bx, by);
    endtask

    task automatic add_tri(input int ax, ay, bx, by, cx, cy);
        cmem[wp++] = {28'h0, CMD_TRI};
        cmem[wp++] = pack_vertex(ax, ay);
        cmem[wp++] = pack_vertex(bx, by);
        cmem[wp++] = pack_vertex(cx, cy);
        ref_tri(ax, ay, bx, by, cx, cy);
    endtask

    task automatic add_end();
        cmem[wp++] = {28'h0, CMD_NOP};
    endtask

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

    task automatic do_clear();
        @(negedge clk); clr = 1'b1;
        @(negedge clk); clr = 1'b0;
        while (clr_busy) @(posedge clk);
        @(negedge clk);
    endtask

    task automatic render(input string tag, input int max_cycles);
        int guard;
        @(negedge clk);
        run = 1'b1;
        @(negedge clk);
        run = 1'b0;
        guard = 0;
        while (!idle && guard < max_cycles) begin
            @(posedge clk);
            guard++;
        end
        if (guard >= max_cycles) begin
            $fdisplay(fd, "  [FAIL] %s: never returned to idle (%0d cycles)",
                      tag, guard);
            errors++;
        end else begin
            $fdisplay(fd, "  rendered in %0d cycles", guard);
        end
        repeat (2) @(negedge clk);
    endtask

    task automatic check_image(input string tag);
        int bad, n_got, n_exp;
        logic [W-1:0] row;
        scenes++;
        bad = 0; n_got = 0; n_exp = 0;
        for (int r = 0; r < H; r++) begin
            fb_row(r, row);
            for (int c = 0; c < W; c++) begin
                if (row[c])    n_got++;
                if (exp[r][c]) n_exp++;
            end
            if (row !== exp[r]) begin
                bad++;
                if (bad <= 3) begin
                    $fdisplay(fd, "    row %0d got %h", r, row);
                    $fdisplay(fd, "          exp %h", exp[r]);
                end
            end
        end
        if (bad == 0)
            $fdisplay(fd, "  [PASS] %-20s %0d pixels", tag, n_got);
        else begin
            $fdisplay(fd, "  [FAIL] %s: %0d rows differ (%0d pixels lit, %0d expected)",
                      tag, bad, n_got, n_exp);
            errors += bad;
        end
    endtask

    task automatic dump_pgm(input string fname);
        int f;
        logic [W-1:0] row;
        f = $fopen(fname, "w");
        if (f == 0) return;
        $fdisplay(f, "P2"); $fdisplay(f, "%0d %0d", W, H); $fdisplay(f, "255");
        for (int r = 0; r < H; r++) begin
            fb_row(r, row);
            for (int c = 0; c < W; c++) $fwrite(f, "%0d ", row[c] ? 255 : 0);
            $fdisplay(f, "");
        end
        $fclose(f);
        $fdisplay(fd, "  wrote %s", fname);
    endtask

    task automatic dump_ascii();
        string line;
        logic [W-1:0] a, b;
        $fdisplay(fd, "");
        for (int r = 0; r < H; r += 2) begin
            fb_row(r, a);
            fb_row(r + 1, b);
            line = "    ";
            for (int c = 0; c < W; c += 2)
                line = {line, ((a[c] | a[c+1] | b[c] | b[c+1])) ? "#" : "."};
            $fdisplay(fd, "%s", line);
        end
        $fdisplay(fd, "");
    endtask

    task automatic run_scene(input string tag, input string fname, input int budget);
        do_clear();
        render(tag, budget);
        check_image(tag);
        dump_pgm(fname);
        dump_ascii();
    endtask

    initial begin
        fd = $fopen("raster_core_tb.log", "w");
        $fdisplay(fd, "=== raster_core_tb (integration) ===");
        $fdisplay(fd, "");

        scene_reset();
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "S0: clear with an empty list");
        scene_reset();
        add_end();
        run_scene("empty scene", "scene_0_empty.pgm", 5000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S1: a single line");
        scene_reset();
        add_line(8, 8, 118, 54);
        add_end();
        run_scene("one line", "scene_1_line.pgm", 20000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S2: a single triangle");
        scene_reset();
        add_tri(20, 6, 100, 24, 45, 56);
        add_end();
        run_scene("one triangle", "scene_2_tri.pgm", 40000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S3: lines and triangles interleaved");
        scene_reset();
        add_line(0, 0, W-1, 0);
        add_tri(10, 10, 55, 18, 22, 44);
        add_line(0, H-1, W-1, H-1);
        add_tri(70, 12, 120, 20, 95, 46);
        add_line(0, 0, 0, H-1);
        add_line(W-1, 0, W-1, H-1);
        add_end();
        run_scene("mixed scene", "scene_3_mixed.pgm", 80000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S4: primitives hanging off the screen");
        scene_reset();
        add_tri(-25, -15, 45, 8, -10, 40);
        add_tri(95, 40, 190, 52, 105, 88);
        add_line(-20, 30, 150, 36);
        add_end();
        run_scene("clipped scene", "scene_4_clipped.pgm", 80000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S5: degenerate primitives mixed with real ones");
        scene_reset();
        add_tri(30, 30, 40, 40, 50, 50);
        add_line(60, 20, 60, 20); 
        add_tri(15, 15, 15, 15, 15, 15);
        add_tri(70, 8, 118, 20, 88, 40);
        add_end();
        run_scene("degenerates", "scene_5_degenerate.pgm", 60000);

        $fdisplay(fd, "");
        $fdisplay(fd, "S6: same list rendered twice (state must reset)");
        run_scene("re-render", "scene_6_rerender.pgm", 60000);

        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  scenes : %0d", scenes);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== raster_core_tb (integration) ===");
        $display("  scenes : %0d", scenes);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote raster_core_tb.log and scene_*.pgm");
        $display("");
        $stop;
    end

endmodule
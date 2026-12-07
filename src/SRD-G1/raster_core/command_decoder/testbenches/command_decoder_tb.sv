`timescale 1ns/1ps

module command_decoder_tb;
    import gpu_pkg::*;

    logic        clk = 1'b0;
    logic        rst_n = 1'b0;
    logic        run = 1'b0;
    logic        idle;
    logic [15:0] cmd_addr;
    logic        cmd_re;
    logic [31:0] cmd_data;
    vertex_t     ln_v0, ln_v1;
    logic        ln_start, ln_done;
    vertex_t     tr_v0, tr_v1, tr_v2;
    logic        tr_start, tr_done;
    logic        unsupported;

    always #5 clk = ~clk;

    command_decoder dut (
        .clk(clk), .rst_n(rst_n), .run(run), .idle(idle),
        .cmd_addr(cmd_addr), .cmd_re(cmd_re), .cmd_data(cmd_data),
        .ln_v0(ln_v0), .ln_v1(ln_v1), .ln_start(ln_start), .ln_done(ln_done),
        .tr_v0(tr_v0), .tr_v1(tr_v1), .tr_v2(tr_v2),
        .tr_start(tr_start), .tr_done(tr_done),
        .unsupported(unsupported)
    );

    int fd;
    int errors = 0;
    int cases  = 0;

    logic [31:0] cmem [0:1023];
    always @(posedge clk) begin
        if (cmd_re) cmd_data <= cmem[cmd_addr[9:0]];
    end

    typedef struct {
        int kind;           // 1 = line, 2 = triangle
        int x0, y0, x1, y1, x2, y2;
    } issue_t;

    issue_t expect_q [$];
    issue_t got_q    [$];

    int wp;   // display-list write pointer

    function automatic logic [31:0] pack_vertex(input int x, input int y);
        return {{(32-2*CW){1'b0}}, y[CW-1:0], x[CW-1:0]};
    endfunction

    task automatic list_reset();
        wp = 0;
        expect_q.delete();
        for (int i = 0; i < 1024; i++) cmem[i] = 32'h0;   // NOP everywhere
    endtask

    task automatic add_line(input int ax, ay, bx, by);
        issue_t e;
        cmem[wp++] = {28'h0, CMD_LINE};
        cmem[wp++] = pack_vertex(ax, ay);
        cmem[wp++] = pack_vertex(bx, by);
        e.kind = 1;
        e.x0 = ax; e.y0 = ay; e.x1 = bx; e.y1 = by; e.x2 = 0; e.y2 = 0;
        expect_q.push_back(e);
    endtask

    task automatic add_tri(input int ax, ay, bx, by, cx, cy);
        issue_t e;
        cmem[wp++] = {28'h0, CMD_TRI};
        cmem[wp++] = pack_vertex(ax, ay);
        cmem[wp++] = pack_vertex(bx, by);
        cmem[wp++] = pack_vertex(cx, cy);
        e.kind = 2;
        e.x0 = ax; e.y0 = ay; e.x1 = bx; e.y1 = by; e.x2 = cx; e.y2 = cy;
        expect_q.push_back(e);
    endtask

    task automatic add_dispatch();
        cmem[wp++] = {28'h0, CMD_DISPATCH};    // reserved; must not hang
    endtask

    task automatic add_end();
        cmem[wp++] = {28'h0, CMD_NOP};
    endtask

    int  ln_lat = 3, tr_lat = 7;
    int  ln_ctr = 0, tr_ctr = 0;
    logic ln_busy = 1'b0, tr_busy = 1'b0;

    always @(posedge clk) begin
        ln_done <= 1'b0;
        if (!rst_n) begin ln_busy <= 1'b0; ln_ctr <= 0; end
        else if (ln_start) begin
            if (ln_busy || tr_busy) begin
                $fdisplay(fd, "  [FAIL] ln_start while a unit is already busy");
                errors++;
            end
            ln_busy <= 1'b1; ln_ctr <= ln_lat;
        end else if (ln_busy) begin
            if (ln_ctr == 0) begin ln_done <= 1'b1; ln_busy <= 1'b0; end
            else             ln_ctr <= ln_ctr - 1;
        end
    end

    always @(posedge clk) begin
        tr_done <= 1'b0;
        if (!rst_n) begin tr_busy <= 1'b0; tr_ctr <= 0; end
        else if (tr_start) begin
            if (ln_busy || tr_busy) begin
                $fdisplay(fd, "  [FAIL] tr_start while a unit is already busy");
                errors++;
            end
            tr_busy <= 1'b1; tr_ctr <= tr_lat;
        end else if (tr_busy) begin
            if (tr_ctr == 0) begin tr_done <= 1'b1; tr_busy <= 1'b0; end
            else             tr_ctr <= tr_ctr - 1;
        end
    end

    logic ln_start_q = 1'b0, tr_start_q = 1'b0;

    always @(posedge clk) begin
        ln_start_q <= ln_start;
        tr_start_q <= tr_start;
        if (rst_n) begin
            if (ln_start && tr_start) begin
                $fdisplay(fd, "  [FAIL] ln_start and tr_start in the same cycle");
                errors++;
            end
            if (ln_start && ln_start_q) begin
                $fdisplay(fd, "  [FAIL] ln_start held for more than one cycle");
                errors++;
            end
            if (tr_start && tr_start_q) begin
                $fdisplay(fd, "  [FAIL] tr_start held for more than one cycle");
                errors++;
            end
            if (ln_start) begin
                issue_t g;
                g.kind = 1;
                g.x0 = int'($signed(ln_v0.x)); g.y0 = int'($signed(ln_v0.y));
                g.x1 = int'($signed(ln_v1.x)); g.y1 = int'($signed(ln_v1.y));
                g.x2 = 0; g.y2 = 0;
                got_q.push_back(g);
            end
            if (tr_start) begin
                issue_t g;
                g.kind = 2;
                g.x0 = int'($signed(tr_v0.x)); g.y0 = int'($signed(tr_v0.y));
                g.x1 = int'($signed(tr_v1.x)); g.y1 = int'($signed(tr_v1.y));
                g.x2 = int'($signed(tr_v2.x)); g.y2 = int'($signed(tr_v2.y));
                got_q.push_back(g);
            end
        end
    end

    task automatic run_list(input string tag, input int max_cycles);
        int guard;
        got_q.delete();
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
            $fdisplay(fd, "  [FAIL] %s: never returned to idle", tag);
            errors++;
        end
        repeat (2) @(negedge clk);
    endtask

    task automatic check_list(input string tag);
        int bad;
        cases++;
        bad = 0;
        if (got_q.size() != expect_q.size()) begin
            $fdisplay(fd, "  [FAIL] %s: issued %0d primitives, expected %0d",
                      tag, got_q.size(), expect_q.size());
            bad++;
        end else begin
            foreach (got_q[i]) begin
                if (got_q[i].kind != expect_q[i].kind) begin
                    $fdisplay(fd, "  [FAIL] %s: primitive %0d kind %0d, expected %0d",
                              tag, i, got_q[i].kind, expect_q[i].kind);
                    bad++;
                end else begin
                    if (got_q[i].x0 != expect_q[i].x0 || got_q[i].y0 != expect_q[i].y0 ||
                        got_q[i].x1 != expect_q[i].x1 || got_q[i].y1 != expect_q[i].y1 ||
                        (got_q[i].kind == 2 &&
                         (got_q[i].x2 != expect_q[i].x2 || got_q[i].y2 != expect_q[i].y2))) begin
                        $fdisplay(fd, "  [FAIL] %s: prim %0d vertices (%0d,%0d)(%0d,%0d)(%0d,%0d), expected (%0d,%0d)(%0d,%0d)(%0d,%0d)",
                                  tag, i,
                                  got_q[i].x0, got_q[i].y0, got_q[i].x1, got_q[i].y1, got_q[i].x2, got_q[i].y2,
                                  expect_q[i].x0, expect_q[i].y0, expect_q[i].x1, expect_q[i].y1, expect_q[i].x2, expect_q[i].y2);
                        bad++;
                    end
                end
            end
        end
        if (bad == 0)
            $fdisplay(fd, "  [PASS] %-26s %0d primitives", tag, got_q.size());
        errors += bad;
    endtask

    initial begin
        fd = $fopen("cmd_dec_tb.log", "w");
        $fdisplay(fd, "=== command_decoder_tb ===");
        $fdisplay(fd, "");

        list_reset();
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        $fdisplay(fd, "T1: one line");
        list_reset();
        add_line(10, 12, 60, 40);
        add_end();
        run_list("one line", 2000);
        check_list("one line");

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: one triangle");
        list_reset();
        add_tri(5, 5, 50, 10, 20, 40);
        add_end();
        run_list("one triangle", 2000);
        check_list("one triangle");

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: mixed display list");
        list_reset();
        add_line(0, 0, 127, 0);
        add_tri(10, 10, 60, 20, 25, 50);
        add_line(5, 60, 120, 60);
        add_tri(70, 10, 120, 12, 95, 40);
        add_line(64, 0, 64, 63);
        add_end();
        run_list("mixed scene", 4000);
        check_list("mixed scene");

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: negative vertices");
        list_reset();
        add_tri(-30, -20, 40, 10, -10, 45);
        add_line(-5, 70, 200, -3);
        add_end();
        run_list("negative vertices", 2000);
        check_list("negative vertices");

        $fdisplay(fd, "");
        $fdisplay(fd, "T5: empty list (word 0 = NOP)");
        list_reset();
        add_end();
        run_list("empty list", 500);
        check_list("empty list");

        $fdisplay(fd, "");
        $fdisplay(fd, "T6: CMD_DISPATCH is flagged, not fatal");
        list_reset();
        add_line(1, 1, 20, 20);
        add_dispatch();
        add_end();
        run_list("dispatch in list", 2000);
        cases++;
        if (!unsupported) begin
            $fdisplay(fd, "  [FAIL] unsupported was never raised");
            errors++;
        end else begin
            $fdisplay(fd, "  [PASS] %-26s unsupported raised, reached idle",
                      "dispatch in list");
        end

        $fdisplay(fd, "");
        $fdisplay(fd, "T7: long and unequal unit latencies");
        ln_lat = 40; tr_lat = 90;
        list_reset();
        add_tri(10, 10, 60, 20, 25, 50);
        add_line(0, 0, 127, 63);
        add_tri(70, 10, 120, 12, 95, 40);
        add_end();
        run_list("slow units", 8000);
        check_list("slow units");
        ln_lat = 3; tr_lat = 7;

        $fdisplay(fd, "");
        $fdisplay(fd, "T8: second run of the same list");
        run_list("re-run", 8000);
        check_list("re-run");

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  cases  : %0d", cases);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== command_decoder_tb ===");
        $display("  cases  : %0d", cases);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote cmd_dec_tb.log");
        $display("");
        $stop;
    end

endmodule
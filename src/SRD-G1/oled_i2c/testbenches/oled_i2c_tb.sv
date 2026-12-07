`timescale 1ns/1ps

module oled_i2c_tb;
    import gpu_pkg::*;

    localparam int W     = FB_W;
    localparam int H     = FB_H;
    localparam int PAGES = H / 8;

    logic clk = 1'b0;
    logic rst_n = 1'b0;
    always #5 clk = ~clk;

    logic          fb_we = 1'b0;
    logic [XW-1:0] fb_wx = '0;
    logic [YW-1:0] fb_wy = '0;
    logic          fb_wval = 1'b0;
    logic          fb_clr = 1'b0;
    logic          fb_clr_busy;

    logic [XW-1:0] rx;
    logic [YW-1:0] ry;
    logic          rpix;

    framebuffer #(.W(W), .H(H)) u_fb (
        .clk(clk), .rst_n(rst_n),
        .we(fb_we), .wbank(1'b0), .wx(fb_wx), .wy(fb_wy), .wval(fb_wval),
        .rbank(1'b0), .rx(rx), .ry(ry), .rpix(rpix),
        .clr(fb_clr), .clr_busy(fb_clr_busy)
    );

    tri1 scl;
    tri1 sda;
    logic frame_tick, nack;
    logic dut_rst_n = 1'b0;

    oled_i2c #(
        .CLK_HZ(27_000_000),
        .I2C_HZ(3_375_000),
        .I2C_ADDR(7'h3C)
    ) dut (
        .clk(clk), .rst_n(dut_rst_n),
        .rx(rx), .ry(ry), .rpix(rpix),
        .scl(scl), .sda(sda),
        .frame_tick(frame_tick), .nack(nack)
    );

    logic       ack_drive = 1'b0;
    assign sda = ack_drive ? 1'b0 : 1'bz;

    logic [7:0] sh;
    int         bitcnt = 0;
    logic       in_xfer = 1'b0;
    byte        rxq [$];
    int         starts = 0, stops = 0;

    always @(negedge sda) if (scl === 1'b1) begin
        in_xfer = 1'b1; bitcnt = 0; starts++;
    end
    always @(posedge sda) if (scl === 1'b1 && in_xfer) begin
        in_xfer = 1'b0; bitcnt = 0; stops++;
    end

    always @(posedge scl) if (in_xfer) begin
        if (bitcnt < 8) sh = {sh[6:0], (sda === 1'b1)};
        bitcnt = bitcnt + 1;
    end

    always @(negedge scl) if (in_xfer) begin
        if (bitcnt == 8)      ack_drive = 1'b1;
        else if (bitcnt == 9) begin
            ack_drive = 1'b0;
            rxq.push_back(sh);
            bitcnt = 0;
        end else ack_drive = 1'b0;
    end

    logic ref_fb [0:H-1][0:W-1];

    task automatic fb_write(input int x, input int y, input bit v);
        @(negedge clk);
        fb_we = 1'b1; fb_wx = XW'(x); fb_wy = YW'(y); fb_wval = v;
        @(negedge clk);
        fb_we = 1'b0;
        if (x >= 0 && x < W && y >= 0 && y < H) ref_fb[y][x] = v;
    endtask

    int fd, errors = 0, checks = 0;

    function automatic byte exp_init(input int i);
        case (i)
            0: exp_init = 8'hAE;  1: exp_init = 8'hD5;  2: exp_init = 8'h80;
            3: exp_init = 8'hA8;  4: exp_init = 8'h3F;  5: exp_init = 8'hD3;
            6: exp_init = 8'h00;  7: exp_init = 8'h40;  8: exp_init = 8'h8D;
            9: exp_init = 8'h14; 10: exp_init = 8'h20; 11: exp_init = 8'h00;
           12: exp_init = 8'hA1; 13: exp_init = 8'hC8; 14: exp_init = 8'hDA;
           15: exp_init = 8'h12; 16: exp_init = 8'h81; 17: exp_init = 8'hCF;
           18: exp_init = 8'hD9; 19: exp_init = 8'hF1; 20: exp_init = 8'hDB;
           21: exp_init = 8'h40; 22: exp_init = 8'hA4; 23: exp_init = 8'hA6;
           24: exp_init = 8'h2E; 25: exp_init = 8'hAF;
            default: exp_init = 8'hE3;
        endcase
    endfunction

    task automatic expect_byte(input string tag, input int idx, input byte want);
        checks++;
        if (rxq[idx] !== want) begin
            $fdisplay(fd, "  [FAIL] %s: byte %0d = %02h, expected %02h",
                      tag, idx, rxq[idx], want);
            errors++;
        end
    endtask

    int base;
    byte want;
    initial begin
        fd = $fopen("oled_tb.log", "w");
        $fdisplay(fd, "=== oled_i2c_tb ===");
        $fdisplay(fd, "");

        foreach (ref_fb[y,x]) ref_fb[y][x] = 1'b0;

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        fb_clr = 1'b1; @(negedge clk); fb_clr = 1'b0;
        while (fb_clr_busy) @(posedge clk);
        @(negedge clk);

        for (int c = 0; c < W; c++) begin
            fb_write(c, 0,   1'b1);
            fb_write(c, H-1, 1'b1);
        end
        for (int r = 0; r < H; r++) begin
            fb_write(0,   r, 1'b1);
            fb_write(W-1, r, 1'b1);
        end
        for (int c = 0; c < W; c++) fb_write(c, (c * H) / W, 1'b1);
        for (int r = 5; r < 13; r++)
            for (int c = 9; c < 17; c++) fb_write(c, r, 1'b1);

        $fdisplay(fd, "framebuffer loaded; releasing the driver");
        @(negedge clk);
        dut_rst_n = 1'b1;

        @(posedge frame_tick);
        repeat (400) @(posedge clk);

        $fdisplay(fd, "bytes captured on the wire: %0d", rxq.size());
        $fdisplay(fd, "START conditions: %0d   STOP conditions: %0d", starts, stops);
        $fdisplay(fd, "");

        $fdisplay(fd, "T1: init transaction");
        expect_byte("init addr", 0, 8'h78);
        expect_byte("init ctrl", 1, 8'h00);
        for (int i = 0; i < 26; i++) begin
            want = exp_init(i);
            expect_byte("init cmd", 2 + i, want);
        end
        if (errors == 0) $fdisplay(fd, "  [PASS] 26 init commands correct");

        $fdisplay(fd, "");
        $fdisplay(fd, "T2: window transaction");
        base = 28;
        expect_byte("win addr", base + 0, 8'h78);
        expect_byte("win ctrl", base + 1, 8'h00);
        expect_byte("col cmd",  base + 2, 8'h21);
        expect_byte("col lo",   base + 3, 8'h00);
        expect_byte("col hi",   base + 4, 8'(W-1));
        expect_byte("page cmd", base + 5, 8'h22);
        expect_byte("page lo",  base + 6, 8'h00);
        expect_byte("page hi",  base + 7, 8'(PAGES-1));

        $fdisplay(fd, "");
        $fdisplay(fd, "T3: data transaction and GDDRAM transpose");
        base = 36;
        expect_byte("data addr", base + 0, 8'h78);
        expect_byte("data ctrl", base + 1, 8'h40);

        if (rxq.size() < base + 2 + W*PAGES) begin
            $fdisplay(fd, "  [FAIL] only %0d bytes, expected at least %0d",
                      rxq.size(), base + 2 + W*PAGES);
            errors++;
        end else begin
            int bad = 0;
            for (int p = 0; p < PAGES; p++) begin
                for (int c = 0; c < W; c++) begin
                    byte got, exp;
                    exp = 8'h0;
                    for (int b = 0; b < 8; b++)
                        if (ref_fb[p*8 + b][c]) exp[b] = 1'b1;
                    got = rxq[base + 2 + p*W + c];
                    checks++;
                    if (got !== exp) begin
                        bad++;
                        if (bad <= 5)
                            $fdisplay(fd, "  [FAIL] page %0d col %0d = %02h, expected %02h",
                                      p, c, got, exp);
                    end
                end
            end
            if (bad == 0)
                $fdisplay(fd, "  [PASS] all %0d data bytes match the transposed framebuffer",
                          W*PAGES);
            errors += bad;
        end

        $fdisplay(fd, "");
        $fdisplay(fd, "T4: protocol");
        checks++;
        if (nack) begin
            $fdisplay(fd, "  [FAIL] driver saw a NACK");
            errors++;
        end else $fdisplay(fd, "  [PASS] every byte acknowledged");
        checks++;
        if (starts < 3 || stops < 3 || (starts - stops) > 1) begin
            $fdisplay(fd, "  [FAIL] %0d STARTs / %0d STOPs (want >=3 each, at most 1 open)",
                      starts, stops);
            errors++;
        end else
            $fdisplay(fd, "  [PASS] %0d transactions complete, %0d open",
                      stops, starts - stops);

        $fdisplay(fd, "");
        $fdisplay(fd, "=== SUMMARY ===");
        $fdisplay(fd, "  checks : %0d", checks);
        $fdisplay(fd, "  errors : %0d", errors);
        $fdisplay(fd, "  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $fclose(fd);

        $display("");
        $display("=== oled_i2c_tb ===");
        $display("  checks : %0d", checks);
        $display("  errors : %0d", errors);
        $display("  RESULT : %s", (errors == 0) ? "PASS" : "FAIL");
        $display("  wrote oled_tb.log");
        $display("");
        $stop;
    end

endmodule
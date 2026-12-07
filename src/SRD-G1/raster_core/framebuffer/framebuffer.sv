module framebuffer
    import gpu_pkg::*;
#(
    parameter int W = FB_W,
    parameter int H = FB_H
)(
    input  logic          clk,
    input  logic          rst_n,

    input  logic          we,
    input  logic          wbank,
    input  logic [XW-1:0] wx,
    input  logic [YW-1:0] wy,
    input  logic          wval,

    input  logic          rbank,
    input  logic [XW-1:0] rx,
    input  logic [YW-1:0] ry,
    output logic          rpix,

    // clear
    input  logic          clr,
    output logic          clr_busy
);
    localparam int XI  = $clog2(W);
    localparam int YI  = $clog2(H);
    localparam int PIX = W * H;
    localparam int AW  = XI + YI;

    logic mem [0:2*PIX-1];

    logic [AW-1:0] clr_a;
    logic          clearing;
    assign clr_busy = clearing;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            clearing <= 1'b0;
            clr_a    <= '0;
        end else if (clr && !clearing) begin
            clearing <= 1'b1;
            clr_a    <= '0;
        end else if (clearing) begin
            if (clr_a == AW'(PIX-1)) clearing <= 1'b0;
            else                     clr_a    <= clr_a + 1'b1;
        end
    end

    wire          wr_en  = clearing | (we & (wx < XW'(W)) & (wy < YW'(H)));
    wire [AW-1:0] wr_off = clearing ? clr_a : {wy[YI-1:0], wx[XI-1:0]};
    wire          wr_d   = clearing ? 1'b0  : wval;
    wire [AW-1:0] rd_off = {ry[YI-1:0], rx[XI-1:0]};

    always_ff @(posedge clk) begin
        if (wr_en) mem[{wbank, wr_off}] <= wr_d;
        rpix <= mem[{rbank, rd_off}];
    end

endmodule
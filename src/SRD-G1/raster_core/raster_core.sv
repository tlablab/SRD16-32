module raster_core
    import gpu_pkg::*;
#(
    parameter int W = FB_W,
    parameter int H = FB_H
)(
    input  logic         clk,
    input  logic         rst_n,

    input  logic         run,
    output logic         idle,
    output logic         unsupported,

    output logic [15:0]  cmd_addr,
    output logic         cmd_re,
    input  logic [31:0]  cmd_data,

    input  logic         target,

    input  logic         clr,
    output logic         clr_busy,

    input  logic         wbank,
    input  logic         rbank,
    input  logic [XW-1:0] rx,
    input  logic [YW-1:0] ry,
    output logic          rpix,

    input  logic         wbank1,
    input  logic         rbank1,
    input  logic [XW-1:0] rx1,
    input  logic [YW-1:0] ry1,
    output logic          rpix1
);
    vertex_t     ln_v0, ln_v1;
    logic        ln_start, ln_done;
    vertex_t     tr_v0, tr_v1, tr_v2;
    logic        tr_start, tr_done;

    tri_setup_t  tri_setup;
    logic        tri_setup_valid;

    fragment_t   ln_frag,  tr_frag,  fb_frag;
    logic        ln_valid, ln_ready;
    logic        tr_valid, tr_ready;
    logic        fb_valid, fb_ready;

    logic        ln_busy, tr_busy;
    logic        clr_busy0, clr_busy1;

    command_decoder u_cmd (
        .clk         (clk),
        .rst_n       (rst_n),
        .run         (run),
        .idle        (idle),
        .cmd_addr    (cmd_addr),
        .cmd_re      (cmd_re),
        .cmd_data    (cmd_data),
        .ln_v0       (ln_v0),
        .ln_v1       (ln_v1),
        .ln_start    (ln_start),
        .ln_done     (ln_done),
        .tr_v0       (tr_v0),
        .tr_v1       (tr_v1),
        .tr_v2       (tr_v2),
        .tr_start    (tr_start),
        .tr_done     (tr_done),
        .unsupported (unsupported)
    );

    line_raster u_line (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (ln_start),
        .v0         (ln_v0),
        .v1         (ln_v1),
        .frag       (ln_frag),
        .frag_valid (ln_valid),
        .frag_ready (ln_ready),
        .busy       (ln_busy),
        .done       (ln_done)
    );

    triangle_setup u_tsetup (
        .clk         (clk),
        .rst_n       (rst_n),
        .start       (tr_start),
        .v0          (tr_v0),
        .v1          (tr_v1),
        .v2          (tr_v2),
        .setup       (tri_setup),
        .setup_valid (tri_setup_valid)
    );

    triangle_raster u_traster (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (tri_setup_valid),
        .setup      (tri_setup),
        .frag       (tr_frag),
        .frag_valid (tr_valid),
        .frag_ready (tr_ready),
        .busy       (tr_busy),
        .done       (tr_done)
    );

    frag_mux u_fmux (
        .in0       (ln_frag),
        .in0_valid (ln_valid),
        .in0_ready (ln_ready),
        .in1       (tr_frag),
        .in1_valid (tr_valid),
        .in1_ready (tr_ready),
        .out       (fb_frag),
        .out_valid (fb_valid),
        .out_ready (fb_ready)
    );

    assign fb_ready = ~clr_busy;

    wire fb_we = fb_valid & fb_ready;

    framebuffer #(.W(W), .H(H)) u_fb0 (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (fb_we & ~target),
        .wbank    (wbank),
        .wx       (fb_frag.x),
        .wy       (fb_frag.y),
        .wval     (1'b1),
        .rbank    (rbank),
        .rx       (rx),
        .ry       (ry),
        .rpix     (rpix),
        .clr      (clr & ~target),
        .clr_busy (clr_busy0)
    );

    framebuffer #(.W(W), .H(H)) u_fb1 (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (fb_we &  target),
        .wbank    (wbank1),
        .wx       (fb_frag.x),
        .wy       (fb_frag.y),
        .wval     (1'b1),
        .rbank    (rbank1),
        .rx       (rx1),
        .ry       (ry1),
        .rpix     (rpix1),
        .clr      (clr &  target),
        .clr_busy (clr_busy1)
    );

    assign clr_busy = target ? clr_busy1 : clr_busy0;

endmodule
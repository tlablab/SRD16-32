module clk_rst_unit (
    input  logic clk_in,
    input  logic rst_n_in,
    output logic clk,
    output logic rst_n,
    output logic locked
);
    logic pll_clk, pll_locked;

    pll u_pll (
        .clk_in  (clk_in),
        .clk_out (pll_clk),
        .locked  (pll_locked)
    );

    assign clk    = pll_clk;
    assign locked = pll_locked;

    reset_sync u_rsync (
        .clk         (clk),
        .rst_n_async (rst_n_in & pll_locked),
        .rst_n_sync  (rst_n)
    );
endmodule
module pll (
    input  logic clk_in,
    output logic clk_out,
    output logic locked
);
    assign locked  = 1'b1;
    assign clk_out = clk_in;
    /*
    Gowin_rPLL u_pll (
        .clkout(clk_out), //output clkout
        .clkin(clk_in) //input clkin
    );
    */
endmodule
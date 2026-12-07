module gpio (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        sel,
    input  logic [3:0]  addr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata,

    input  logic [7:0]  pin_in_a,
    output logic [7:0]  pin_out_a,
    output logic [7:0]  pin_oe_a,
    input  logic [7:0]  pin_in_b,
    output logic [7:0]  pin_out_b,
    output logic [7:0]  pin_oe_b,
    input  logic [7:0]  pin_in_c,
    output logic [7:0]  pin_out_c,
    output logic [7:0]  pin_oe_c,
    input  logic [7:0]  pin_in_d,
    output logic [7:0]  pin_out_d,
    output logic [7:0]  pin_oe_d,

    output logic [7:0]  pin_sync_a,
    output logic [7:0]  pin_sync_b,
    output logic [7:0]  pin_sync_c,
    output logic [7:0]  pin_sync_d
);
    wire [1:0] port_sel = addr[3:2]; 
    wire [1:0] reg_sel  = addr[1:0]; 

    wire sel_a = sel & (port_sel == 2'd0);
    wire sel_b = sel & (port_sel == 2'd1);
    wire sel_c = sel & (port_sel == 2'd2);
    wire sel_d = sel & (port_sel == 2'd3);

    logic [31:0] rdata_a, rdata_b, rdata_c, rdata_d;

    gpio_port u_port_a (
        .clk(clk), .rst_n(rst_n), .sel(sel_a), .addr(reg_sel),
        .wdata(wdata), .we(we), .rdata(rdata_a),
        .pin_in(pin_in_a), .pin_out(pin_out_a), .pin_oe(pin_oe_a),
        .pin_sync(pin_sync_a)
    );

    gpio_port u_port_b (
        .clk(clk), .rst_n(rst_n), .sel(sel_b), .addr(reg_sel),
        .wdata(wdata), .we(we), .rdata(rdata_b),
        .pin_in(pin_in_b), .pin_out(pin_out_b), .pin_oe(pin_oe_b),
        .pin_sync(pin_sync_b)
    );

    gpio_port u_port_c (
        .clk(clk), .rst_n(rst_n), .sel(sel_c), .addr(reg_sel),
        .wdata(wdata), .we(we), .rdata(rdata_c),
        .pin_in(pin_in_c), .pin_out(pin_out_c), .pin_oe(pin_oe_c),
        .pin_sync(pin_sync_c)
    );

    gpio_port u_port_d (
        .clk(clk), .rst_n(rst_n), .sel(sel_d), .addr(reg_sel),
        .wdata(wdata), .we(we), .rdata(rdata_d),
        .pin_in(pin_in_d), .pin_out(pin_out_d), .pin_oe(pin_oe_d),
        .pin_sync(pin_sync_d)
    );

    always_comb begin
        case (port_sel)
            2'd0:    rdata = rdata_a;
            2'd1:    rdata = rdata_b;
            2'd2:    rdata = rdata_c;
            default: rdata = rdata_d;
        endcase
    end

endmodule
module gpio_port (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        sel,
    input  logic [1:0]  addr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata,

    input  logic [7:0]  pin_in,
    output logic [7:0]  pin_out,
    output logic [7:0]  pin_oe, 

    output logic [7:0]  pin_sync
);
    logic [7:0] ddr_reg, port_reg;
    logic [7:0] in_s1, in_s2;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            in_s1 <= 8'h0;
            in_s2 <= 8'h0;
        end else begin
            in_s1 <= pin_in;
            in_s2 <= in_s1;
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            ddr_reg  <= 8'h0; 
            port_reg <= 8'h0; 
        end else if (sel & we) begin
            case (addr)
                2'd0: ddr_reg  <= wdata[7:0];
                2'd1: port_reg <= wdata[7:0];
                default: ;
            endcase
        end
    end

    assign pin_out  = port_reg;
    assign pin_oe   = ddr_reg;
    assign pin_sync = in_s2;

    always_comb begin
        case (addr)
            2'd0:    rdata = {24'h0, ddr_reg};
            2'd1:    rdata = {24'h0, port_reg};
            2'd2:    rdata = {24'h0, in_s2};
            default: rdata = 32'h0;
        endcase
    end

endmodule
module if_id_reg (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         en,
    input  wire         clr,

    input  wire [31:0]  pc_in,
    input  wire [31:0]  pc4_in,
    input  wire         valid_in,

    output logic [31:0] pc_out,
    output logic [31:0] pc4_out,
    output logic        valid_out
);

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            pc_out    <= '0;
            pc4_out   <= '0;
            valid_out <= 1'b0;
        end
        else if (en) begin
            pc_out    <= pc_in;
            pc4_out   <= pc4_in;
            valid_out <= valid_in;
        end
    end

endmodule
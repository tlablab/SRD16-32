module ex_mem_reg
    import srd16_pkg::*;
(
    input  wire         clk,
    input  wire         rst_n,
    input  wire         en,
    input  wire         clr,

    input  wire [31:0]  alu_res_in,
    input  wire [31:0]  store_data_in,
    input  wire [31:0]  pc4_in,
    input  wire [31:0]  next_pc_in,
    input  wire [3:0]   rd_in,
    input  ctrl_t       ctrl_in,

    output logic [31:0] alu_res_out,
    output logic [31:0] store_data_out,
    output logic [31:0] pc4_out,
    output logic [31:0] next_pc_out,
    output logic [3:0]  rd_out,
    output ctrl_t       ctrl_out
);

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            alu_res_out    <= '0;
            store_data_out <= '0;
            pc4_out        <= '0;
            next_pc_out    <= '0;
            rd_out         <= '0;
            ctrl_out       <= '0;
        end
        else if (en) begin
            alu_res_out    <= alu_res_in;
            store_data_out <= store_data_in;
            pc4_out        <= pc4_in;
            next_pc_out    <= next_pc_in;
            rd_out         <= rd_in;
            ctrl_out       <= ctrl_in;
        end
    end

endmodule
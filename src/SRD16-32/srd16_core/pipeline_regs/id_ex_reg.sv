module id_ex_reg
    import srd16_pkg::*;
(
    input  wire         clk,
    input  wire         rst_n,
    input  wire         en,
    input  wire         clr,

    input  wire [31:0]  rs1_val_in,
    input  wire [31:0]  rs2_val_in,
    input  wire [31:0]  imm_in,
    input  wire [31:0]  pc_in,
    input  wire [31:0]  pc4_in,
    input  wire [3:0]   rs1_id_in,
    input  wire [3:0]   rs2_id_in,
    input  wire [3:0]   rd_in,
    input  ctrl_t       ctrl_in,

    output logic [31:0] rs1_val_out,
    output logic [31:0] rs2_val_out,
    output logic [31:0] imm_out,
    output logic [31:0] pc_out,
    output logic [31:0] pc4_out,
    output logic [3:0]  rs1_id_out,
    output logic [3:0]  rs2_id_out,
    output logic [3:0]  rd_out,
    output ctrl_t       ctrl_out
);

    always_ff @(posedge clk) begin
        if (!rst_n || clr) begin
            rs1_val_out <= '0;
            rs2_val_out <= '0;
            imm_out     <= '0;
            pc_out      <= '0;
            pc4_out     <= '0;
            rs1_id_out  <= '0;
            rs2_id_out  <= '0;
            rd_out      <= '0;
            ctrl_out    <= '0;
        end
        else if (en) begin
            rs1_val_out <= rs1_val_in;
            rs2_val_out <= rs2_val_in;
            imm_out     <= imm_in;
            pc_out      <= pc_in;
            pc4_out     <= pc4_in;
            rs1_id_out  <= rs1_id_in;
            rs2_id_out  <= rs2_id_in;
            rd_out      <= rd_in;
            ctrl_out    <= ctrl_in;
        end
    end

endmodule
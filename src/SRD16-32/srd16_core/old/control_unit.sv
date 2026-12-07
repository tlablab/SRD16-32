module control_unit #(

)(
    input logic [31:0] instr,
    input logic [3:0] rs1_id, rs2_id,
    input logic [3:0] rs1_ex, rs2_ex,
    input logic [3:0] rd_ex, rd_mem,
    input logic [3:0] rd_wb,
    input logic reg_write_mem, reg_write_wb, mem_read_ex, branch_taken,
    output logic [14:0] ctrl,
    output logic [31:0] imm,
    output logic stall, flush,
    output logic [1:0] forward_a, forward_b
);

endmodule
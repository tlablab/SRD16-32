module cond_eval (
    input logic [31:0] rs1_val, rs2_val,
    input logic bne,
    output logic cond_true
);

    assign cond_true = (rs1_val == rs2_val) ^ bne;

endmodule
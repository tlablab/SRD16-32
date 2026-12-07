module agu (
    input  logic [31:0] rs1_val, imm,
    output logic [31:0] addr
);

    assign addr = rs1_val + imm;

endmodule
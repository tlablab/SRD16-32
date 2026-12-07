module imm_gen import srd16_pkg::*; (
    input logic [31:0] instr,
    output logic [31:0] imm
);

    always_comb begin
        unique case (instr[4:0])
            OP_IMM, LW, JALR, SW, BR: imm = {{20{instr[31]}}, instr[31:20]};
            JAL:                      imm = {{12{instr[31]}}, instr[31:12]};
            LUI:                      imm = {instr[31:12], 12'b0};
            default:                  imm = 32'b0;
        endcase
    end

endmodule
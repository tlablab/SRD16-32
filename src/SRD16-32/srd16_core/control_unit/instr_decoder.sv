module instr_decoder import srd16_pkg::*; (
    input logic [31:0] instr,
    output logic [4:0] alu_op,
    output logic alu_src, mem_read, mem_write, reg_write,
    output logic [1:0] wb_sel,
    output logic is_branch, is_jump, jalr, bne, illegal,
    output logic [1:0] mem_size,
    output logic mem_unsigned,
    output logic is_system,
    output logic [1:0] sys_op,
    output logic [2:0] wb_src
);

    always_comb begin
        alu_op       = F_ADD;
        alu_src      = 1'b1;
        mem_read     = 1'b0;
        mem_write    = 1'b0;
        reg_write    = 1'b0;
        wb_sel       = 2'b00;
        wb_src       = 3'b001;
        is_branch    = 1'b0;
        is_jump      = 1'b0;
        jalr         = 1'b0;
        bne          = 1'b0;
        illegal      = 1'b0;
        mem_size     = 2'b00;
        mem_unsigned = 1'b0;
        is_system    = 1'b0;
        sys_op       = 2'b00;

        unique case (instr[4:0])
            OP:     begin alu_op = instr[21:17]; alu_src = 1'b0; reg_write = 1'b1; end
            OP_IMM: begin alu_op = {1'b0, instr[16:13]}; alu_src = 1'b1; reg_write = 1'b1; end
            LW:     begin
                mem_read     = 1'b1; reg_write = 1'b1;
                wb_sel       = 2'b01; wb_src = 3'b010;   // load
                mem_size     = instr[18:17];             // funct3[1:0]
                mem_unsigned = instr[19];                // funct3[2]
            end
            SW:     begin
                mem_write    = 1'b1;
                mem_size     = instr[18:17];
            end
            LUI:    begin reg_write = 1'b1; end
            BR:     begin is_branch = 1'b1; bne = instr[17]; end
            JAL:    begin is_jump = 1'b1; reg_write = 1'b1; wb_sel = 2'b10; wb_src = 3'b100; end
            JALR:   begin is_jump = 1'b1; jalr = 1'b1; reg_write = 1'b1; wb_sel = 2'b10; wb_src = 3'b100; end
            SYSTEM: begin
                is_system = 1'b1;
                sys_op    = instr[14:13];         // funct4[1:0]
                reg_write = (instr[16:13] == {2'b00, SYS_MFSR});
            end
            default: illegal = 1'b1;
        endcase
    end

endmodule
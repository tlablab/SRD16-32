package srd16_pkg;
    //PRIMARY
    localparam logic [4:0] OP     = 5'b00000;
    localparam logic [4:0] OP_IMM = 5'b00001;
    localparam logic [4:0] LW     = 5'b00010;
    localparam logic [4:0] SW     = 5'b00011;
    localparam logic [4:0] LUI    = 5'b00100;
    localparam logic [4:0] BR     = 5'b00101;
    localparam logic [4:0] JAL    = 5'b00110;
    localparam logic [4:0] JALR   = 5'b00111;
    localparam logic [4:0] SYSTEM = 5'b01000;

    // SYSTEM funct4 ([16:13]), = sys_op when is_system: 00 RETI, 01 WFI,
    // 10 MFSR, 11 MTSR.
    localparam logic [1:0] SYS_RETI = 2'b00;
    localparam logic [1:0] SYS_WFI  = 2'b01;
    localparam logic [1:0] SYS_MFSR = 2'b10;
    localparam logic [1:0] SYS_MTSR = 2'b11;

    // System register indices
    localparam logic [3:0] SR_EPC    = 4'd0;
    localparam logic [3:0] SR_CAUSE  = 4'd1;
    localparam logic [3:0] SR_STATUS = 4'd2;
    
    //ALU
    localparam logic [4:0] F_ADD  = 5'b00000;
    localparam logic [4:0] F_SUB  = 5'b00001;
    localparam logic [4:0] F_AND  = 5'b00010;
    localparam logic [4:0] F_OR   = 5'b00011;
    localparam logic [4:0] F_XOR  = 5'b00100;
    localparam logic [4:0] F_SLL  = 5'b00101;
    localparam logic [4:0] F_SRL  = 5'b00110;
    localparam logic [4:0] F_SRA  = 5'b00111;
    localparam logic [4:0] F_SLT  = 5'b01000;
    localparam logic [4:0] F_SLTU = 5'b01001;
    localparam logic [4:0] F_MUL    = 5'b10000;
    localparam logic [4:0] F_MULH   = 5'b10001;
    localparam logic [4:0] F_MULHSU = 5'b10010;
    localparam logic [4:0] F_MULHU  = 5'b10011;
    localparam logic [4:0] F_DIV    = 5'b10100;
    localparam logic [4:0] F_DIVU   = 5'b10101;
    localparam logic [4:0] F_REM    = 5'b10110;
    localparam logic [4:0] F_REMU   = 5'b10111;
    
    localparam logic [2:0] F3_W  = 3'b000;
    localparam logic [2:0] F3_B  = 3'b001;
    localparam logic [2:0] F3_H  = 3'b010;
    localparam logic [2:0] F3_BU = 3'b101;
    localparam logic [2:0] F3_HU = 3'b110;

    localparam int WB_SRC_ALU  = 0;
    localparam int WB_SRC_LOAD = 1;
    localparam int WB_SRC_PC4  = 2;

    typedef struct packed {
        logic [4:0] alu_op;
        logic       alu_src;
        logic       mem_read;
        logic       mem_write;
        logic       reg_write;
        logic [1:0] wb_sel;
        logic       is_branch;
        logic       is_jump;
        logic       jalr;
        logic       bne;
        logic [1:0] mem_size;
        logic       mem_unsigned; 
        logic       is_system;
        logic [1:0] sys_op; 
        logic [2:0] wb_src;
    } ctrl_t;    
    
endpackage
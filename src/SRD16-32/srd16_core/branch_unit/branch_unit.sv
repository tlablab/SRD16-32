module branch_unit (
    input  logic [31:0] rs1_val,
    input  logic [31:0] rs2_val,
    input  logic        is_branch,
    input  logic        bne,
    input  logic        is_jump,
    input  logic        jalr,

    output logic [1:0]  pc_sel,
    output logic        taken,
    output logic        flush
);

    logic cond_true;

    cond_eval u_cond_eval (
        .rs1_val   (rs1_val),
        .rs2_val   (rs2_val),
        .bne       (bne),
        .cond_true (cond_true)
    );

    redirect_ctrl u_redirect_ctrl (
        .cond_true (cond_true),
        .is_branch (is_branch),
        .is_jump   (is_jump),
        .jalr      (jalr),
        .pc_sel    (pc_sel),
        .taken     (taken),
        .flush     (flush)
    );

endmodule
module redirect_ctrl (
    input  logic cond_true,
    input  logic is_branch,
    input  logic is_jump,
    input  logic jalr,

    output logic [1:0] pc_sel,
    output logic taken,
    output logic flush
);

    assign taken = (is_branch && cond_true) || is_jump;
    assign flush = taken;

    assign pc_sel = !taken ? 2'b00 : jalr  ? 2'b10 : 2'b01;
    
endmodule
module fetch_unit (
    input  logic            clk,
    input  logic            rst_n,
    input  logic            stall,
    input  logic [1:0]   pc_sel,
    input  logic [31:0] branch_target,
    input  logic [31:0] jalr_target,
    input  logic           sys_redirect,
    input  logic [31:0] sys_target,
    output logic [31:0] imem_addr,
    input    logic [31:0] imem_rdata,
    output logic [31:0] instr,
    output logic [31:0] pc,
    output logic [31:0] pc_plus4
);

    logic [31:0] pc_next;
    logic [1:0]  pc_sel_eff;

    assign pc_plus4  = pc + 32'd4;
    assign imem_addr = pc;
    assign instr     = imem_rdata;

    assign pc_sel_eff = sys_redirect ? 2'b11 : pc_sel;

    pc_next_mux u_pcmux (
        .pc_sel        (pc_sel_eff),
        .pc_plus4      (pc_plus4),
        .branch_target (branch_target),
        .jalr_target   (jalr_target),
        .system_target (sys_target),
        .pc_next       (pc_next)
    );

    program_counter u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .stall   (stall),
        .pc_next (pc_next),
        .pc      (pc)
    );

endmodule
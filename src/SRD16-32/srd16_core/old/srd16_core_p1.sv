module srd16_core import srd16_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,
 
    output logic [31:0] imem_addr,
    input  logic [31:0] imem_rdata,
 
    output logic [31:0] dmem_addr,
    output logic [31:0] dmem_wdata,
    output logic        dmem_we,
    output logic        dmem_req,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_ready
);
 
    logic [31:0] instr, pc, pc_plus4;
    logic [1:0]  pc_sel;
    logic [31:0] jalr_target, branch_target;
 
    logic [4:0]  alu_op;
    logic        alu_src, dec_mem_read, dec_mem_write, dec_reg_write;
    logic [1:0]  wb_sel;
    logic        is_branch, is_jump, jalr, bne, illegal;
    logic [31:0] imm;
 
    logic [3:0]  raddr1, raddr2, waddr;
    logic [31:0] rdata1, rdata2, wb_data;
    logic        rf_we;
 
    logic [31:0] alu_a, alu_b, alu_res;
    logic        alu_busy, alu_start, is_muldiv;
 
    logic        br_taken, br_flush;
 
    logic [31:0] load_data;
    logic        lsu_mem_read, lsu_mem_write, lsu_stall, lsu_misaligned;
 
    logic        pc_stall, mem_en, wb_en;
 
    assign raddr1 = (instr[4:0] == LUI) ? 4'd0 : instr[12:9];
    assign raddr2 = instr[16:13];
    assign waddr  = instr[8:5];
 
    assign alu_a = rdata1;
    assign alu_b = alu_src ? imm : rdata2;
 
    assign is_muldiv = alu_op[4];
 
    assign lsu_mem_read  = dec_mem_read  & mem_en;
    assign lsu_mem_write = dec_mem_write & mem_en;
    assign rf_we         = dec_reg_write & wb_en;
 
    assign jalr_target = alu_res;
 
    branch_target_adder u_bta (
        .pc     (pc),
        .imm    (imm),
        .target (branch_target)
    );
 
    fetch_unit u_fetch (
        .clk           (clk),
        .rst_n         (rst_n),
        .stall         (pc_stall),
        .pc_sel        (pc_sel),
        .branch_target (branch_target),
        .jalr_target   (jalr_target),
        .imem_addr     (imem_addr),
        .imem_rdata    (imem_rdata),
        .instr         (instr),
        .pc            (pc),
        .pc_plus4      (pc_plus4)
    );
 
    instr_decoder u_decode (
        .instr     (instr),
        .alu_op    (alu_op),
        .alu_src   (alu_src),
        .mem_read  (dec_mem_read),
        .mem_write (dec_mem_write),
        .reg_write (dec_reg_write),
        .wb_sel    (wb_sel),
        .is_branch (is_branch),
        .is_jump   (is_jump),
        .jalr      (jalr),
        .bne       (bne),
        .illegal   (illegal)
    );
 
    imm_gen u_imm (
        .instr (instr),
        .imm   (imm)
    );
 
    wb_mux u_wb_mux (
        .wb_sel    (wb_sel),
        .alu_res   (alu_res),
        .load_data (load_data),
        .pc_plus4  (pc_plus4),
        .wdata     (wb_data)
    );
 
    register_file u_regfile (
        .clk    (clk),
        .rst_n  (rst_n),
        .raddr1 (raddr1),
        .raddr2 (raddr2),
        .rdata1 (rdata1),
        .rdata2 (rdata2),
        .waddr  (waddr),
        .we     (rf_we),
        .wdata  (wb_data)
    );
 
    alu u_alu (
        .clk    (clk),
        .rst_n  (rst_n),
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .start  (alu_start),
        .result (alu_res),
        .busy   (alu_busy)
    );
 
    branch_unit u_branch (
        .rs1_val   (rdata1),
        .rs2_val   (rdata2),
        .is_branch (is_branch),
        .bne       (bne),
        .is_jump   (is_jump),
        .jalr      (jalr),
        .pc_sel    (pc_sel),
        .taken     (br_taken),
        .flush     (br_flush)
    );
 
    load_store_unit u_lsu (
        .addr       (alu_res),
        .wdata      (rdata2),
        .mem_read   (lsu_mem_read),
        .mem_write  (lsu_mem_write),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_req   (dmem_req),
        .dmem_rdata (dmem_rdata),
        .dmem_ready (dmem_ready),
        .load_data  (load_data),
        .misaligned (lsu_misaligned),
        .stall      (lsu_stall)
    );
 
    fsm_sequencer u_seq (
        .clk           (clk),
        .rst_n         (rst_n),
        .dec_mem_read  (dec_mem_read),
        .dec_mem_write (dec_mem_write),
        .is_muldiv     (is_muldiv),
        .alu_busy      (alu_busy),
        .lsu_stall     (lsu_stall),
        .pc_stall      (pc_stall),
        .alu_start     (alu_start),
        .mem_en        (mem_en),
        .wb_en         (wb_en)
    );
 
endmodule
module srd16_core import srd16_pkg::*; #(
    parameter int LATE_LOAD_FWD = 0
) (
    input  logic        clk,
    input  logic        rst_n,

    output logic [31:0] imem_addr,
    output logic        imem_re,
    input  logic [31:0] imem_rdata,

    output logic [31:0] dmem_addr,
    output logic [31:0] dmem_wdata,
    output logic        dmem_we,
    output logic [3:0]  dmem_be,
    output logic        dmem_req,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_ready,

    input  logic        irq_req,
    input  logic [3:0]  irq_vector
);

    logic [31:0] if_instr, if_pc, if_pc4;

    logic [31:0] id_instr, id_pc, id_pc4, id_imm;
    logic [3:0]  id_rs1, id_rs2, id_rd, id_raddr1, id_raddr2;
    logic [31:0] id_rdata1, id_rdata2;
    logic        id_valid;
    ctrl_t       id_ctrl;

    logic [31:0] ex_rs1_val, ex_rs2_val, ex_imm, ex_pc, ex_pc4;
    logic [3:0]  ex_rs1, ex_rs2, ex_rd;
    ctrl_t       ex_ctrl;
    logic [31:0] ex_a, ex_b, ex_alu_a, ex_alu_b, ex_alu_res;
    logic [31:0] ex_muldiv_a, ex_muldiv_b;
    logic [31:0] ex_muldiv_op_a, ex_muldiv_op_b;
    logic [31:0] ex_branch_target, ex_jalr_target;
    logic        ex_alu_busy, ex_alu_start, ex_first;
    logic        ex_taken, ex_flush_req;
    logic [1:0]  ex_pc_sel;

    logic [31:0] mem_alu_res, mem_store_data, mem_pc4, mem_next_pc, mem_load_data, mem_fwd_data;
    logic [3:0]  mem_rd;
    ctrl_t       mem_ctrl;
    logic        mem_misaligned, mem_lsu_stall;

    logic [31:0] wb_alu_res, wb_load_data, wb_pc4, wb_next_pc, wb_data;
    logic [3:0]  wb_rd;
    ctrl_t       wb_ctrl;

    logic [1:0]  fwd_a, fwd_b;
    logic        load_use, load_use_raw, ex_stall, mem_stall;
    logic        pc_stall;
    logic        if_id_en, if_id_clr, id_ex_en, id_ex_clr;
    logic        ex_mem_en, ex_mem_clr, mem_wb_en, mem_wb_clr;

    logic [31:0] epc_reg, cause_reg;
    logic        int_enable;

    logic        wb_valid; 
    logic        irq_accept; 

    logic        ex_is_reti, ex_is_wfi, ex_is_mfsr, ex_is_mtsr;
    logic [31:0] ex_sysreg_val;
    logic [31:0] ex_alu_res_eff; 

    logic        sys_redirect;
    logic [31:0] sys_target;

    assign ex_stall  = ex_alu_busy | (ex_is_wfi & ~irq_req);
    assign mem_stall = mem_lsu_stall;

    assign pc_stall   = load_use | ex_stall | mem_stall;

    assign if_id_en   = ~(load_use | ex_stall | mem_stall);
    assign if_id_clr  = ex_taken | irq_accept;

    assign imem_re    = if_id_en;

    assign id_ex_en   = ~(ex_stall | mem_stall);
    assign id_ex_clr  = ex_taken | load_use | irq_accept;

    assign ex_mem_en  = ~mem_stall;
    assign ex_mem_clr = ex_stall | irq_accept;

    assign mem_wb_en  = 1'b1;
    assign mem_wb_clr = mem_stall;

    assign sys_redirect = irq_accept | (ex_is_reti & ~pc_stall);
    assign sys_target    = irq_accept ? {26'h0, irq_vector, 2'b00} : epc_reg;

    fetch_unit u_fetch (
        .clk           (clk),
        .rst_n         (rst_n),
        .stall         (pc_stall),
        .pc_sel        (ex_pc_sel),
        .branch_target (ex_branch_target),
        .jalr_target   (ex_jalr_target),
        .sys_redirect  (sys_redirect),
        .sys_target    (sys_target),
        .imem_addr     (imem_addr),
        .imem_rdata    (imem_rdata),
        .instr         (if_instr),
        .pc            (if_pc),
        .pc_plus4      (if_pc4)
    );

    assign id_instr = if_instr;

    if_id_reg u_if_id (
        .clk       (clk),
        .rst_n     (rst_n),
        .en        (if_id_en),
        .clr       (if_id_clr),
        .pc_in     (if_pc),    .pc_out    (id_pc),
        .pc4_in    (if_pc4),   .pc4_out   (id_pc4),
        .valid_in  (1'b1),     .valid_out (id_valid)
    );

    logic [4:0] id_alu_op;
    logic       id_alu_src, id_mem_read, id_mem_write, id_reg_write;
    logic [1:0] id_wb_sel;
    logic       id_is_branch, id_is_jump, id_jalr, id_bne, id_illegal;
    logic [1:0] id_mem_size;
    logic       id_mem_unsigned;
    logic       id_is_system;
    logic [1:0] id_sys_op;
    logic [2:0] id_wb_src;


    instr_decoder u_decode (
        .instr        (id_instr),
        .alu_op       (id_alu_op),
        .alu_src      (id_alu_src),
        .mem_read     (id_mem_read),
        .mem_write    (id_mem_write),
        .reg_write    (id_reg_write),
        .wb_sel       (id_wb_sel),
        .is_branch    (id_is_branch),
        .is_jump      (id_is_jump),
        .jalr         (id_jalr),
        .bne          (id_bne),
        .illegal      (id_illegal),
        .mem_size     (id_mem_size),
        .mem_unsigned (id_mem_unsigned),
        .is_system    (id_is_system),
        .wb_src       (id_wb_src),
        .sys_op       (id_sys_op)
    );

    imm_gen u_imm (.instr (id_instr), .imm (id_imm));

    always_comb begin
        if (!id_valid) begin
            id_ctrl = '0;
        end else begin
            id_ctrl.alu_op    = id_alu_op;
            id_ctrl.alu_src   = id_alu_src;
            id_ctrl.mem_read  = id_mem_read;
            id_ctrl.mem_write = id_mem_write;
            id_ctrl.reg_write = id_reg_write;
            id_ctrl.wb_sel    = id_wb_sel;
            id_ctrl.is_branch = id_is_branch;
            id_ctrl.is_jump   = id_is_jump;
            id_ctrl.jalr      = id_jalr;
            id_ctrl.bne       = id_bne;
            id_ctrl.mem_size     = id_mem_size;
            id_ctrl.mem_unsigned = id_mem_unsigned;
            id_ctrl.is_system    = id_is_system;
            id_ctrl.sys_op       = id_sys_op;
            id_ctrl.wb_src       = id_wb_src;
        end
    end

    assign id_rs1 = id_instr[12:9];
    wire id_is_mtsr = id_is_system & (id_sys_op == SYS_MTSR);
    assign id_rs2 = id_is_mtsr ? id_instr[8:5] : id_instr[16:13];
    assign id_rd  = id_instr[8:5];

    assign id_raddr1 = (id_instr[4:0] == LUI) ? 4'd0 : id_rs1;
    assign id_raddr2 = id_rs2;

    register_file #(.WRITE_FIRST(1'b1)) u_regfile (
        .clk    (clk),
        .rst_n  (rst_n),
        .raddr1 (id_raddr1),  .rdata1 (id_rdata1),
        .raddr2 (id_raddr2),  .rdata2 (id_rdata2),
        .waddr  (wb_rd),
        .we     (wb_ctrl.reg_write),
        .wdata  (wb_data)
    );

    id_ex_reg u_id_ex (
        .clk         (clk),
        .rst_n       (rst_n),
        .en          (id_ex_en),
        .clr         (id_ex_clr),
        .rs1_val_in  (id_rdata1), .rs1_val_out (ex_rs1_val),
        .rs2_val_in  (id_rdata2), .rs2_val_out (ex_rs2_val),
        .imm_in      (id_imm),    .imm_out     (ex_imm),
        .pc_in       (id_pc),     .pc_out      (ex_pc),
        .pc4_in      (id_pc4),    .pc4_out     (ex_pc4),
        .rs1_id_in   (id_rs1),    .rs1_id_out  (ex_rs1),
        .rs2_id_in   (id_rs2),    .rs2_id_out  (ex_rs2),
        .rd_in       (id_rd),     .rd_out      (ex_rd),
        .ctrl_in     (id_ctrl),   .ctrl_out    (ex_ctrl)
    );

    logic        wb_is_load;
    logic [31:0] wb_nonload;
    logic        fwd_a_wb_load, fwd_b_wb_load;
    logic [31:0] ex_a_early, ex_b_early;

    assign wb_is_load = (wb_ctrl.wb_sel == 2'b01);
    assign wb_nonload = wb_ctrl.wb_sel[1] ? wb_pc4 : wb_alu_res;

    assign fwd_a_wb_load = (fwd_a == 2'b10) & wb_is_load;
    assign fwd_b_wb_load = (fwd_b == 2'b10) & wb_is_load;

     always_comb begin
        if (LATE_LOAD_FWD != 0) begin
            ex_a_early = (fwd_a == 2'b01) ? mem_fwd_data
                       : (fwd_a == 2'b10) ? wb_nonload
                       :                    ex_rs1_val;
            ex_b_early = (fwd_b == 2'b01) ? mem_fwd_data
                       : (fwd_b == 2'b10) ? wb_nonload
                       :                    ex_rs2_val;
            ex_a = fwd_a_wb_load ? wb_load_data : ex_a_early;
            ex_b = fwd_b_wb_load ? wb_load_data : ex_b_early;
        end else begin
            ex_a_early = 32'h0;
            ex_b_early = 32'h0;
            ex_a = (fwd_a == 2'b10) ? wb_data
                 : (fwd_a == 2'b01) ? mem_fwd_data
                 :                    ex_rs1_val;
            ex_b = (fwd_b == 2'b10) ? wb_data
                 : (fwd_b == 2'b01) ? mem_fwd_data
                 :                    ex_rs2_val;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) ex_first <= 1'b0;
        else        ex_first <= id_ex_en;
    end
    assign ex_alu_start = ex_first & ex_ctrl.alu_op[4];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_muldiv_a <= 32'h0;
            ex_muldiv_b <= 32'h0;
        end else if (ex_alu_start) begin
            ex_muldiv_a <= ex_a;
            ex_muldiv_b <= ex_ctrl.alu_src ? ex_imm : ex_b;
        end
    end

    assign ex_alu_a = ex_a;
    assign ex_alu_b = ex_ctrl.alu_src ? ex_imm : ex_b;

    assign ex_muldiv_op_a = ex_alu_start ? ex_a
                                         : ex_muldiv_a;
    assign ex_muldiv_op_b = ex_alu_start ? (ex_ctrl.alu_src ? ex_imm : ex_b)
                                         : ex_muldiv_b;

    alu u_alu (
        .clk      (clk),
        .rst_n    (rst_n),
        .a        (ex_alu_a),
        .b        (ex_alu_b),
        .muldiv_a (ex_muldiv_op_a),
        .muldiv_b (ex_muldiv_op_b),
        .alu_op   (ex_ctrl.alu_op),
        .start    (ex_alu_start),
        .result   (ex_alu_res),
        .busy     (ex_alu_busy)
    );

    assign ex_is_reti = ex_ctrl.is_system & (ex_ctrl.sys_op == SYS_RETI);
    assign ex_is_wfi  = ex_ctrl.is_system & (ex_ctrl.sys_op == SYS_WFI);
    assign ex_is_mfsr = ex_ctrl.is_system & (ex_ctrl.sys_op == SYS_MFSR);
    assign ex_is_mtsr = ex_ctrl.is_system & (ex_ctrl.sys_op == SYS_MTSR);

    always_comb begin
        unique case (ex_rs1)
            SR_EPC:    ex_sysreg_val = epc_reg;
            SR_CAUSE:  ex_sysreg_val = cause_reg;
            SR_STATUS: ex_sysreg_val = {31'h0, int_enable};
            default:   ex_sysreg_val = 32'h0;
        endcase
    end

    assign ex_alu_res_eff = ex_is_mfsr ? ex_sysreg_val : ex_alu_res;

    branch_target_adder u_bta (
        .pc     (ex_pc),
        .imm    (ex_imm),
        .target (ex_branch_target)
    );

    assign ex_jalr_target = ex_a + ex_imm;

    branch_unit u_branch (
        .rs1_val   (ex_a),
        .rs2_val   (ex_b),
        .is_branch (ex_ctrl.is_branch),
        .bne       (ex_ctrl.bne),
        .is_jump   (ex_ctrl.is_jump),
        .jalr      (ex_ctrl.jalr),
        .pc_sel    (ex_pc_sel),
        .taken     (ex_taken),
        .flush     (ex_flush_req)
    );

    logic [31:0] ex_next_pc;
    always_comb begin
        unique case (ex_pc_sel)
            2'b00:   ex_next_pc = ex_pc4;
            2'b01:   ex_next_pc = ex_branch_target;
            2'b10:   ex_next_pc = ex_jalr_target;
            default: ex_next_pc = ex_pc4;
        endcase
    end

    ex_mem_reg u_ex_mem (
        .clk            (clk),
        .rst_n          (rst_n),
        .en             (ex_mem_en),
        .clr            (ex_mem_clr),
        .alu_res_in     (ex_alu_res_eff), .alu_res_out    (mem_alu_res),
        .store_data_in  (ex_b),       .store_data_out (mem_store_data),
        .pc4_in         (ex_pc4),     .pc4_out        (mem_pc4),
        .next_pc_in     (ex_next_pc), .next_pc_out    (mem_next_pc),
        .rd_in          (ex_rd),      .rd_out         (mem_rd),
        .ctrl_in        (ex_ctrl),    .ctrl_out       (mem_ctrl)
    );

    load_store_unit u_lsu (
        .addr       (mem_alu_res),
        .wdata      (mem_store_data),
        .mem_read   (mem_ctrl.mem_read),
        .mem_write  (mem_ctrl.mem_write),
        .mem_size   (mem_ctrl.mem_size),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_be    (dmem_be),
        .dmem_req   (dmem_req),
        .dmem_rdata (dmem_rdata),
        .dmem_ready (dmem_ready),
        .load_data  (mem_load_data),
        .misaligned (mem_misaligned),
        .stall      (mem_lsu_stall)
    );

    assign mem_fwd_data = (mem_ctrl.wb_sel == 2'b10) ? mem_pc4 : mem_alu_res;

    mem_wb_reg u_mem_wb (
        .clk           (clk),
        .rst_n         (rst_n),
        .en            (mem_wb_en),
        .clr           (mem_wb_clr),
        .alu_res_in    (mem_alu_res),   .alu_res_out   (wb_alu_res),
        .pc4_in        (mem_pc4),       .pc4_out       (wb_pc4),
        .next_pc_in    (mem_next_pc),   .next_pc_out   (wb_next_pc),
        .rd_in         (mem_rd),        .rd_out        (wb_rd),
        .ctrl_in       (mem_ctrl),      .ctrl_out      (wb_ctrl)
    );

    assign wb_valid   = (wb_ctrl != '0);
    assign irq_accept = int_enable & irq_req & wb_valid & ~pc_stall;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            int_enable <= 1'b0;
        end else if (irq_accept) begin
            int_enable <= 1'b0;
        end else if (ex_is_reti & ~pc_stall) begin
            int_enable <= 1'b1;
        end else if (ex_is_mtsr & ~pc_stall & (ex_rs1 == SR_STATUS)) begin
            int_enable <= ex_b[0];
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            epc_reg <= 32'h0;
        end else if (irq_accept) begin
            epc_reg <= wb_next_pc;
        end else if (ex_is_mtsr & ~pc_stall & (ex_rs1 == SR_EPC)) begin
            epc_reg <= ex_b;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cause_reg <= 32'h0;
        end else if (irq_accept) begin
            cause_reg <= {28'h0, irq_vector};
        end else if (ex_is_mtsr & ~pc_stall & (ex_rs1 == SR_CAUSE)) begin
            cause_reg <= ex_b;
        end
    end

    logic [31:0] load_val_o;
    assign wb_load_data = load_val_o;
    

    wb_mux u_wb_mux (
        .wb_src       (wb_ctrl.wb_src),
        .alu_res      (wb_alu_res),
        .pc_plus4     (wb_pc4),
        .dmem_rdata   (dmem_rdata),
        .addr_lo      (wb_alu_res[1:0]),
        .mem_size     (wb_ctrl.mem_size),
        .mem_unsigned (wb_ctrl.mem_unsigned),
        .wdata        (wb_data),
        .load_val_o   (load_val_o)
    );

    hazard_unit u_hazard (
        .rs1_id       (id_rs1),
        .rs2_id       (id_rs2),
        .rd_ex        (ex_rd),
        .mem_read_ex  (ex_ctrl.mem_read),
        .load_use     (load_use_raw)
    );

    assign load_use = load_use_raw & id_valid;

    forwarding_unit u_forward (
        .rs1_ex         (ex_rs1),
        .rs2_ex         (ex_rs2),
        .rd_mem         (mem_rd),
        .rd_wb          (wb_rd),
        .reg_write_mem  (mem_ctrl.reg_write),
        .reg_write_wb   (wb_ctrl.reg_write),
        .forward_a      (fwd_a),
        .forward_b      (fwd_b)
    );

endmodule
module muldiv_ctrl #(
    parameter int MUL_LATENCY = 1
)(
    input logic clk,
    input logic rst_n,
    input logic [4:0] alu_op,
    input logic start, mul_done, div_done,
    input logic [63:0] product,
    input logic [31:0] quotient, remainder,
    output logic mul_start, div_start,
    output logic sign_a, sign_b,
    output logic div_signed,
    output logic busy,
    output logic [31:0] result
);

/*
    10000 TO 10111:
    10000 MUL       10100 DIV
    10001 MULH      10101 DIVU
    10010 MULHSU    10110 REM
    10011 MULHU     10111 REMU

    div_signed 1 for DIV/REM, 0 for DIVU/REMU
    MULH sign_a/b = 1;  MULHSU sign_a = 1, sign_b = 0;  MULHU sign_a/b = 0
*/

    logic is_mul, is_div;
    assign is_mul = alu_op[4] & ~alu_op[2];
    assign is_div = alu_op[4] &  alu_op[2];

    typedef enum logic [1:0] { SEL_PROD_LO, SEL_PROD_HI, SEL_QUOT, SEL_REM } sel_e;
    sel_e result_sel;

    always_comb begin
        sign_a = 1'b0;  sign_b = 1'b0;
        div_signed = 1'b0;  result_sel = SEL_PROD_LO;
        unique case (alu_op)
            5'b10000: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_PROD_LO; end //MUL
            5'b10001: begin sign_a = 1'b1; sign_b = 1'b1; div_signed = 1'b0; result_sel = SEL_PROD_HI; end //MULH
            5'b10010: begin sign_a = 1'b1; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_PROD_HI; end //MULHSU
            5'b10011: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_PROD_HI; end //MULHU
            5'b10100: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b1; result_sel = SEL_QUOT;    end //DIV
            5'b10101: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_QUOT;    end //DIVU
            5'b10110: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b1; result_sel = SEL_REM;     end //REM
            5'b10111: begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_REM;     end //REMU
            default : begin sign_a = 1'b0; sign_b = 1'b0; div_signed = 1'b0; result_sel = SEL_PROD_LO; end
        endcase
    end

    always_comb begin
        unique case (result_sel)
            SEL_PROD_LO: result = product[31:0];
            SEL_PROD_HI: result = product[63:32];
            SEL_QUOT   : result = quotient;
            SEL_REM    : result = remainder;
            default    : result = '0;
        endcase
    end

    assign mul_start = start & is_mul;

    logic [1:0] mul_cnt;
    logic       mul_busy;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mul_cnt <= '0;
        end else if (mul_start) begin
            mul_cnt <= 2'(MUL_LATENCY - 1);
        end else if (mul_cnt != 0) begin
            mul_cnt <= mul_cnt - 1'b1;
        end
    end

    assign mul_busy = mul_start | (mul_cnt != 0);

    typedef enum logic [1:0] { IDLE, RUN } state_e;
    state_e div_state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_state <= IDLE;
            div_start <= 1'b0;
        end else begin
            div_start <= 1'b0;
            unique case (div_state)
                IDLE: if (start && is_div) begin
                    div_start <= 1'b1;
                    div_state <= RUN;
                end
                RUN: if (div_done) div_state <= IDLE;
                default: div_state <= IDLE;
            endcase
        end
    end

    wire div_busy = (div_state == RUN) || (div_state == IDLE && start && is_div);

    assign busy = mul_busy | div_busy;

endmodule
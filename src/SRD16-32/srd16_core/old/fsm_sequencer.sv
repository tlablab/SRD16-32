module fsm_sequencer (
    input  logic clk,
    input  logic rst_n,

    input  logic dec_mem_read,
    input  logic dec_mem_write,
    input  logic is_muldiv,
    input  logic alu_busy,
    input  logic lsu_stall,

    output logic pc_stall,
    output logic alu_start,
    output logic mem_en,
    output logic wb_en
);

    typedef enum logic [2:0] {
        S_FETCH,
        S_DECODE,
        S_EXECUTE,
        S_MEM,
        S_WB
    } state_t;

    state_t state, next_state;

    logic is_mem_op;
    assign is_mem_op = dec_mem_read | dec_mem_write;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) state <= S_FETCH;
        else        state <= next_state;
    end

    always_comb begin
        next_state = state;

        unique case (state)

            S_FETCH: begin
                next_state = S_DECODE;
            end

            S_DECODE: begin
                next_state = S_EXECUTE;
            end

            S_EXECUTE: begin
                if (alu_busy) next_state = S_EXECUTE;
                else if (is_mem_op) next_state = S_MEM;
                else next_state = S_WB;
            end

            S_MEM: begin
                if (lsu_stall) next_state = S_MEM;
                else next_state = S_WB;
            end

            S_WB: begin
                next_state = S_FETCH;
            end

            default: next_state = S_FETCH;
        endcase
    end

    always_comb begin
        pc_stall  = 1'b1;
        alu_start = 1'b0;
        mem_en    = 1'b0;
        wb_en     = 1'b0;

        unique case (state)

            S_DECODE: begin
                if(is_muldiv) alu_start = 1'b1;
            end

            S_MEM: begin
                mem_en = 1'b1;
            end

            S_WB: begin
                wb_en = 1'b1;
                pc_stall = 1'b0;
            end

            default: ;
        endcase
    end

endmodule
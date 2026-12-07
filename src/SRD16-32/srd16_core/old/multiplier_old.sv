module multiplier (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [31:0] a, b,
    input  logic        sign_a, sign_b,
    input  logic        start,
    output logic [63:0] product,
    output logic        done
);
 
    logic a_neg, b_neg;
    assign a_neg = sign_a & a[31];
    assign b_neg = sign_b & b[31];
 
    logic [31:0] a_mag, b_mag;
    assign a_mag = a_neg ? (~a + 32'd1) : a;
    assign b_mag = b_neg ? (~b + 32'd1) : b;
    
    typedef enum logic [1:0] { IDLE, RUN, DRAIN, FINISH } state_t;
    state_t state;
 
    logic [1:0]  step;
    logic [15:0] al, ah, bl, bh;
    logic [63:0] accum;
    logic        result_neg;
 
    logic [31:0] pp_reg;
    logic [1:0]  pp_shift;
    logic        pp_valid;
 
    logic [15:0] mul_x, mul_y;
    always_comb begin
        unique case (step)
            2'd0:    begin mul_x = al; mul_y = bl; end   // al*bl  -> << 0
            2'd1:    begin mul_x = ah; mul_y = bl; end   // ah*bl  -> << 16
            2'd2:    begin mul_x = al; mul_y = bh; end   // al*bh  -> << 16
            2'd3:    begin mul_x = ah; mul_y = bh; end   // ah*bh  -> << 32
            default: begin mul_x = 16'b0; mul_y = 16'b0; end
        endcase
    end
 
    logic [31:0] mul_p;
    assign mul_p = mul_x * mul_y;
 
    logic [63:0] pp_aligned;
    always_comb begin
        unique case (pp_shift)
            2'd0:    pp_aligned = {32'b0, pp_reg};          // << 0
            2'd1:    pp_aligned = {16'b0, pp_reg, 16'b0};   // << 16
            2'd2:    pp_aligned = {16'b0, pp_reg, 16'b0};   // << 16
            2'd3:    pp_aligned = {pp_reg, 32'b0};          // << 32
            default: pp_aligned = 64'b0;
        endcase
    end
 
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= IDLE;
            done     <= 1'b0;
            pp_valid <= 1'b0;
            product  <= 64'b0;
            step     <= 2'd0;
            pp_shift <= 2'd0;
        end else begin
            done     <= 1'b0;
            pp_valid <= 1'b0;
 
            unique case (state)
 
                IDLE: begin
                    if (start) begin
                        al         <= a_mag[15:0];
                        ah         <= a_mag[31:16];
                        bl         <= b_mag[15:0];
                        bh         <= b_mag[31:16];
                        result_neg <= a_neg ^ b_neg;
                        accum      <= 64'b0;
                        step       <= 2'd0;
                        state      <= RUN;
                    end
                end
 
                RUN: begin
                    pp_reg   <= mul_p;
                    pp_shift <= step;
                    pp_valid <= 1'b1;
 
                    if (pp_valid) accum <= accum + pp_aligned;
 
                    step <= step + 2'd1;
                    if (step == 2'd3) state <= DRAIN;
                end
 
                DRAIN: begin    
                    accum <= accum + pp_aligned;
                    state <= FINISH;
                end
 
                FINISH: begin
                    product <= result_neg ? (~accum + 64'd1) : accum;
                    done    <= 1'b1;
                    state   <= IDLE;
                end
 
                default: state <= IDLE;
            endcase
        end
    end
 
endmodule
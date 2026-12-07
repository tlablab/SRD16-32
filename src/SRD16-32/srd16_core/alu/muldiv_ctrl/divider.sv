module divider #(

)(
    input logic clk,
    input logic rst_n,
    input logic [31:0] a, b,
    input logic is_signed, // 1 DIV/REM, 0 DIVU/REMU
    input logic start,
    output logic [31:0] quotient, remainder,
    output logic done
);
    typedef enum logic [1:0] { IDLE, RUN, FINISH } state_t;
    state_t state;

    logic [5:0]  count;
    logic [31:0] quo;
    logic [31:0] divisor_mag;
    logic [63:0] rem_work;
    logic        q_neg, r_neg;
    logic        div_zero;

    logic a_neg, b_neg;
    assign a_neg = is_signed & a[31];
    assign b_neg = is_signed & b[31];
    logic [31:0] a_mag, b_mag;
    assign a_mag = a_neg ? (~a + 1'b1) : a;
    assign b_mag = b_neg ? (~b + 1'b1) : b;

    logic [32:0] sub;
    assign sub = {1'b0, rem_work[62:31]} - {1'b0, divisor_mag};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            done  <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: if (start) begin
                    div_zero    <= (b == 32'b0);
                    rem_work    <= {32'b0, a_mag};
                    divisor_mag <= b_mag;
                    quo         <= 32'b0;
                    q_neg       <= a_neg ^ b_neg;
                    r_neg       <= a_neg;
                    count       <= 6'd0;
                    state       <= RUN;
                end

                RUN: begin
                    if (!sub[32]) begin
                        rem_work <= {sub[31:0], rem_work[30:0], 1'b0};
                        quo      <= {quo[30:0], 1'b1};
                    end else begin
                        rem_work <= {rem_work[62:0], 1'b0};
                        quo      <= {quo[30:0], 1'b0};
                    end
                    count <= count + 1'b1;
                    if (count == 6'd31) state <= FINISH;
                end

                FINISH: begin
                    if (div_zero) begin
                        quotient  <= is_signed ? 32'hFFFF_FFFF
                                               : 32'hFFFF_FFFF;
                        remainder <= a;
                    end else begin
                        quotient  <= q_neg ? (~quo + 1'b1) : quo;
                        remainder <= r_neg ? (~rem_work[63:32] + 1'b1)
                                           :  rem_work[63:32];
                    end
                    done  <= 1'b1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule

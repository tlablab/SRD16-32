module line_raster
    import gpu_pkg::*;
(
    input  logic      clk,
    input  logic      rst_n,

    input  logic      start,
    input  vertex_t   v0,
    input  vertex_t   v1,

    output fragment_t frag,
    output logic      frag_valid,
    input  logic      frag_ready,

    output logic      busy,
    output logic      done
);
    typedef enum logic [1:0] { S_IDLE, S_INIT, S_RUN, S_DONE } state_e;
    state_e state, state_n;

    logic signed [CW-1:0] x, y;
    logic signed [CW-1:0] x_end, y_end;
    logic signed [CW:0]   dx, dy;
    logic signed [CW:0]   err;
    logic signed [CW+1:0] e2;

    logic step_x, step_y;

    localparam logic signed [CW-1:0] ONE = 1;
    logic sx, sy;
    logic at_end;

    assign e2     = err <<< 1;
    assign step_x = (e2 >= dy);
    assign step_y = (e2 <= dx);
    assign at_end = (x == x_end) && (y == y_end);

    assign frag.x     = XW'(x);
    assign frag.y     = YW'(y);
    assign frag_valid = (state == S_RUN);

    assign busy = (state != S_IDLE);
    assign done = (state == S_DONE);
    
    wire signed [CW:0] dx_c = (v1.x >= v0.x) ? (CW+1)'(v1.x - v0.x) : (CW+1)'(v0.x - v1.x);
    wire signed [CW:0] dy_c = (v1.y >= v0.y) ? (CW+1)'(v0.y - v1.y) : (CW+1)'(v1.y - v0.y);

    always_comb begin
        state_n = state;
        case (state)
            S_IDLE: if (start)                              state_n = S_INIT;
            S_INIT:                                         state_n = S_RUN;
            S_RUN:  if (frag_valid && frag_ready && at_end) state_n = S_DONE;
            S_DONE:                                         state_n = S_IDLE;
            default:                                        state_n = S_IDLE;
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n) state <= S_IDLE;
        else        state <= state_n;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            x <= '0; y <= '0; x_end <= '0; y_end <= '0;
            dx <= '0; dy <= '0; err <= '0; sx <= 1'b0; sy <= 1'b0;
        end else begin
            case (state)
                S_INIT: begin
                    x     <= v0.x;      y     <= v0.y;
                    x_end <= v1.x;      y_end <= v1.y;
                    sx    <= (v0.x < v1.x);
                    sy    <= (v0.y < v1.y);
                    dx    <= dx_c;
                    dy    <= dy_c;
                    err   <= dx_c + dy_c;
                end
                S_RUN: if (frag_valid && frag_ready && !at_end) begin
                    err <= err + (step_x ? dy : '0) + (step_y ? dx : '0);
                    if (step_x) x <= sx ? x + ONE : x - ONE;
                    if (step_y) y <= sy ? y + ONE : y - ONE;
                end
                default: ;
            endcase
        end
    end

endmodule
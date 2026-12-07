module triangle_setup
    import gpu_pkg::*;
(
    input  logic       clk,
    input  logic       rst_n,

    input  logic       start,
    input  vertex_t    v0,
    input  vertex_t    v1,
    input  vertex_t    v2,

    output tri_setup_t setup,
    output logic       setup_valid
);
    logic signed [EW-1:0] x [3];
    logic signed [EW-1:0] y [3];
    logic signed [EW-1:0] a [3];
    logic signed [EW-1:0] b [3];
    logic signed [EW-1:0] e0 [3];
    logic signed [EW-1:0] area;
    logic                 cw;

    logic signed [CW-1:0] min_x, max_x, min_y, max_y;
    logic                 offscreen;

    logic signed [CW-1:0] bb_min_x, bb_max_x, bb_min_y, bb_max_y;

    function automatic logic signed [CW-1:0] clamp
        (input logic signed [CW-1:0] v, input int hi);
        if (v < 0)            return '0;
        else if (v > CW'(hi)) return CW'(hi);
        else                  return v;
    endfunction

    function automatic logic signed [CW-1:0] min3
        (input logic signed [CW-1:0] p, q, r);
        min3 = (p < q) ? p : q;
        if (r < min3) min3 = r;
    endfunction

    function automatic logic signed [CW-1:0] max3
        (input logic signed [CW-1:0] p, q, r);
        max3 = (p > q) ? p : q;
        if (r > max3) max3 = r;
    endfunction

    localparam int MW = CW + 2;

    logic signed [MW-1:0] mp, mq, mr, ms;
    logic signed [EW-1:0] macc;
    assign macc = EW'(mp * mq) + EW'(mr * ms);

    typedef enum logic [2:0] {
        S_IDLE, S_LOAD, S_AREA, S_E0, S_E1, S_E2, S_DONE
    } state_e;
    state_e state;

    always_comb begin
        bb_min_x = min3(v0.x, v1.x, v2.x);
        bb_max_x = max3(v0.x, v1.x, v2.x);
        bb_min_y = min3(v0.y, v1.y, v2.y);
        bb_max_y = max3(v0.y, v1.y, v2.y);

        unique case (state)
            S_AREA: begin
                mp = MW'(a[0]);  mq = MW'(x[2] - x[0]);
                mr = MW'(b[0]);  ms = MW'(y[2] - y[0]);
            end
            S_E0: begin
                mp = MW'(a[0]);  mq = MW'(EW'(min_x) - x[0]);
                mr = MW'(b[0]);  ms = MW'(EW'(min_y) - y[0]);
            end
            S_E1: begin
                mp = MW'(a[1]);  mq = MW'(EW'(min_x) - x[1]);
                mr = MW'(b[1]);  ms = MW'(EW'(min_y) - y[1]);
            end
            S_E2: begin
                mp = MW'(a[2]);  mq = MW'(EW'(min_x) - x[2]);
                mr = MW'(b[2]);  ms = MW'(EW'(min_y) - y[2]);
            end
            default: begin
                mp = '0; mq = '0; mr = '0; ms = '0;
            end
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            setup_valid <= 1'b0;
            setup.empty <= 1'b1;
        end else begin
            setup_valid <= 1'b0;
            case (state)
                S_IDLE: if (start) begin
                    x[0] <= EW'(v0.x);  y[0] <= EW'(v0.y);
                    x[1] <= EW'(v1.x);  y[1] <= EW'(v1.y);
                    x[2] <= EW'(v2.x);  y[2] <= EW'(v2.y);
                    a[0] <= EW'(v0.y) - EW'(v1.y);  b[0] <= EW'(v1.x) - EW'(v0.x);
                    a[1] <= EW'(v1.y) - EW'(v2.y);  b[1] <= EW'(v2.x) - EW'(v1.x);
                    a[2] <= EW'(v2.y) - EW'(v0.y);  b[2] <= EW'(v0.x) - EW'(v2.x);

                    offscreen <= (bb_max_x < 0) || (bb_min_x > CW'(FB_W-1))
                              || (bb_max_y < 0) || (bb_min_y > CW'(FB_H-1));
                    min_x <= clamp(bb_min_x, FB_W-1);
                    max_x <= clamp(bb_max_x, FB_W-1);
                    min_y <= clamp(bb_min_y, FB_H-1);
                    max_y <= clamp(bb_max_y, FB_H-1);

                    state <= S_LOAD;
                end

                S_LOAD: state <= S_AREA;

                S_AREA: begin
                    area <= macc;
                    if (macc < 0) begin
                        cw <= 1'b1;
                        for (int i = 0; i < 3; i++) begin
                            a[i] <= -a[i];
                            b[i] <= -b[i];
                        end
                    end else begin
                        cw <= 1'b0;
                    end
                    state <= S_E0;
                end

                S_E0: begin e0[0] <= macc; state <= S_E1; end
                S_E1: begin e0[1] <= macc; state <= S_E2; end
                S_E2: begin e0[2] <= macc; state <= S_DONE; end

                S_DONE: begin
                    setup <= '{
                        a:  '{a[0],  a[1],  a[2]},
                        b:  '{b[0],  b[1],  b[2]},
                        e0: '{e0[0], e0[1], e0[2]},
                        min_x: XW'(min_x), max_x: XW'(max_x),
                        min_y: YW'(min_y), max_y: YW'(max_y),
                        empty: (area == 0) || offscreen
                    };
                    setup_valid <= 1'b1;
                    state       <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
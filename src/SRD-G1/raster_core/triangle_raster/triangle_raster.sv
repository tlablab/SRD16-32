module triangle_raster
    import gpu_pkg::*;
(
    input  logic       clk,
    input  logic       rst_n,

    input  logic       start,
    input  tri_setup_t setup,

    output fragment_t  frag,
    output logic       frag_valid,
    input  logic       frag_ready,

    output logic       busy,
    output logic       done
);
    typedef enum logic [1:0] { S_IDLE, S_RUN, S_ROW, S_DONE } state_e;
    state_e state, state_n;

    tri_setup_t st;

    logic [XW-1:0]        px;
    logic [YW-1:0]        py;
    logic signed [EW-1:0] e     [3];
    logic signed [EW-1:0] row_e [3];

    logic pix_inside;
    logic last_x, last_y;

    assign pix_inside = (e[0] >= 0) && (e[1] >= 0) && (e[2] >= 0);
    assign last_x = (px == st.max_x);
    assign last_y = (py == st.max_y);

    assign frag.x     = px;
    assign frag.y     = py;
    assign frag_valid = (state == S_RUN) && pix_inside;

    assign busy = (state != S_IDLE);
    assign done = (state == S_DONE);

    logic advance;
    assign advance = (state == S_RUN) && (!frag_valid || frag_ready);

    always_comb begin
        state_n = state;
        case (state)
            S_IDLE: if (start)                    state_n = setup.empty ? S_DONE : S_RUN;
            S_RUN:  if (advance && last_x)        state_n = last_y ? S_DONE : S_ROW;
            S_ROW:                                state_n = S_RUN;
            S_DONE:                               state_n = S_IDLE;
            default:                              state_n = S_IDLE;
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n) state <= S_IDLE;
        else        state <= state_n;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            px    <= '0; py <= '0;
            e     <= '{default: '0};
            row_e <= '{default: '0};
        end else begin
            case (state)
                S_IDLE: if (start) begin
                    st    <= setup;
                    px    <= setup.min_x;   py <= setup.min_y;
                    e[0]  <= setup.e0[0]; e[1] <= setup.e0[1]; e[2] <= setup.e0[2];     
                    row_e <= setup.e0;
                end
                S_RUN: if (advance && !last_x) begin
                    px <= XW'(px + 1'b1);
                    for (int i=0; i <= 2; i++) begin
                        e[i] <= e[i] + st.a[i];
                    end
                end
                S_ROW: begin
                    py <= YW'(py + 1'b1);
                    px <= st.min_x;
                    for (int i=0; i <= 2; i++) begin
                        row_e[i] <= row_e[i] + st.b[i];
                        e[i]     <= row_e[i] + st.b[i];
                    end 
                end
                default: ;
            endcase
        end
    end

endmodule
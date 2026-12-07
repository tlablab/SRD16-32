module command_decoder import gpu_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,
 
    input  logic        run,
    output logic        idle,
 
    output logic [15:0] cmd_addr,
    output logic        cmd_re,
    input  logic [31:0] cmd_data,
 
    output vertex_t     ln_v0, ln_v1,
    output logic        ln_start,
    input  logic        ln_done,
 
    output vertex_t     tr_v0, tr_v1, tr_v2,
    output logic        tr_start,
    input  logic        tr_done,
 
    output logic        unsupported
);
    typedef enum logic [2:0] {
        S_IDLE,
        S_FETCH_OP,
        S_DECODE_OP,
        S_FETCH_ARG,
        S_DECODE_ARG,
        S_ISSUE,
        S_WAIT,
        S_HALT
    } state_e;
 
    state_e      state, state_n;
 
    logic [15:0] pc;
    cmd_op_e     op;
    logic [1:0]  argc, argn;
    vertex_t     vbuf [3];
 
    wire [3:0] opc_c  = cmd_data[3:0];
    wire [1:0] argc_c = (opc_c == CMD_LINE) ? 2'd2 :
                        (opc_c == CMD_TRI)  ? 2'd3 : 2'd0;
    wire       known  = (opc_c == CMD_LINE) || (opc_c == CMD_TRI) || (opc_c == CMD_NOP);
 
    assign idle     = (state == S_IDLE) || (state == S_HALT);
    assign cmd_addr = pc;
    assign cmd_re   = (state == S_FETCH_OP) || (state == S_FETCH_ARG);
 
    assign ln_start = (state == S_ISSUE) && (op == CMD_LINE);
    assign tr_start = (state == S_ISSUE) && (op == CMD_TRI);
 
    assign ln_v0 = vbuf[0];
    assign ln_v1 = vbuf[1];
    assign tr_v0 = vbuf[0];
    assign tr_v1 = vbuf[1];
    assign tr_v2 = vbuf[2];
 
    always_comb begin
        state_n = state;
        case (state)
            S_IDLE:  if (run)                  state_n = S_FETCH_OP;
            S_FETCH_OP:                        state_n = S_DECODE_OP;
            S_DECODE_OP:                       state_n = (opc_c == CMD_LINE || opc_c == CMD_TRI) ? S_FETCH_ARG : S_HALT;
            S_FETCH_ARG:                       state_n = S_DECODE_ARG;
            S_DECODE_ARG:                      state_n = (argn + 1'b1 == argc) ? S_ISSUE : S_FETCH_ARG;
            S_ISSUE:                           state_n = S_WAIT;
            S_WAIT:  if (ln_done || tr_done)   state_n = S_FETCH_OP;
            S_HALT:                            state_n = S_IDLE;
            default:                           state_n = S_IDLE;
        endcase
    end
 
    always_ff @(posedge clk) begin
        if (!rst_n) state <= S_IDLE;
        else        state <= state_n;
    end
 
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            pc          <= '0;
            op          <= CMD_NOP;
            argc        <= '0;
            argn        <= '0;
            unsupported <= 1'b0;
            vbuf        <= '{default: '0};
        end else begin
            case (state)
                S_IDLE: if (run) begin
                    pc          <= '0;
                    unsupported <= 1'b0;
                end
 
                S_FETCH_OP: pc <= pc + 1'b1;
 
                S_DECODE_OP: begin
                    op   <= cmd_op_e'(opc_c);
                    argc <= argc_c;
                    argn <= '0;
                    if (!known) unsupported <= 1'b1;
                end
 
                S_FETCH_ARG: pc <= pc + 1'b1;
 
                S_DECODE_ARG: begin
                    vbuf[argn].x <= cmd_data[CW-1:0];
                    vbuf[argn].y <= cmd_data[CW+CW-1:CW];
                    argn         <= argn + 1'b1;
                end
 
                default: ;
            endcase
        end
    end
 
endmodule
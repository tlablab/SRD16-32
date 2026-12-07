module gpu_top
    import gpu_pkg::*;
(
    input  logic       clk_in,
    input  logic       rst_n_in,
    inout  wire        oled_scl,
    inout  wire        oled_sda,
    output logic [5:0] led
);
    localparam int TRI_W = 30;
    localparam int TRI_H = 24;
    localparam int X_MIN = 2,  X_MAX = FB_W - TRI_W - 3;
    localparam int Y_MIN = 2,  Y_MAX = FB_H - TRI_H - 3;

    logic clk, rst_n;
    assign clk = clk_in;

    logic [1:0] rst_sync;
    always_ff @(posedge clk or negedge rst_n_in) begin
        if (!rst_n_in) rst_sync <= 2'b00;
        else           rst_sync <= {rst_sync[0], 1'b1};
    end
    assign rst_n = rst_sync[1];

    logic [11:0] px, py;
    logic        dir_x, dir_y;

    function automatic logic [31:0] vtx(input logic [11:0] vx, input logic [11:0] vy);
        return {8'h00, vy, vx};
    endfunction

    function automatic logic [31:0] scene_word(input logic [4:0] i);
        case (i)
            5'd0,  5'd3, 5'd6, 5'd9: scene_word = {28'h0, CMD_LINE};
            5'd1:  scene_word = vtx(12'd0,          12'd0);
            5'd2:  scene_word = vtx(12'(FB_W-1),    12'd0);
            5'd4:  scene_word = vtx(12'd0,          12'(FB_H-1));
            5'd5:  scene_word = vtx(12'(FB_W-1),    12'(FB_H-1));
            5'd7:  scene_word = vtx(12'd0,          12'd0);
            5'd8:  scene_word = vtx(12'd0,          12'(FB_H-1));
            5'd10: scene_word = vtx(12'(FB_W-1),    12'd0);
            5'd11: scene_word = vtx(12'(FB_W-1),    12'(FB_H-1));
            5'd12: scene_word = {28'h0, CMD_TRI};
            5'd13: scene_word = vtx(px,                py);
            5'd14: scene_word = vtx(px + 12'(TRI_W),   py + 12'd8);
            5'd15: scene_word = vtx(px + 12'd12,       py + 12'(TRI_H));
            default: scene_word = 32'h0;
        endcase
    endfunction

    logic          run, idle, unsupported;
    logic [15:0]   cmd_addr;
    logic          cmd_re;
    logic [31:0]   cmd_data;
    logic          clr, clr_busy;
    logic          front;
    logic [XW-1:0] rx;
    logic [YW-1:0] ry;
    logic          rpix;

    always_ff @(posedge clk) begin
        if (cmd_re) cmd_data <= scene_word(cmd_addr[4:0]);
    end

    raster_core u_core (
        .clk(clk), .rst_n(rst_n),
        .run(run), .idle(idle), .unsupported(unsupported),
        .cmd_addr(cmd_addr), .cmd_re(cmd_re), .cmd_data(cmd_data),
        .clr(clr), .clr_busy(clr_busy),
        .wbank(~front), .rbank(front),
        .rx(rx), .ry(ry), .rpix(rpix)
    );

    logic oled_rst_n;
    logic frame_tick, nack;

    oled_i2c #(
        .CLK_HZ  (27_000_000),
        .I2C_HZ  (400_000),
        .I2C_ADDR(7'h3C)
    ) u_oled (
        .clk(clk), .rst_n(oled_rst_n),
        .rx(rx), .ry(ry), .rpix(rpix),
        .scl(oled_scl), .sda(oled_sda),
        .frame_tick(frame_tick), .nack(nack)
    );

    typedef enum logic [2:0] {
        T_RESET, T_CLEAR, T_CLRWAIT, T_RUN, T_RUNWAIT, T_SWAP
    } tstate_e;
    tstate_e tstate;

    logic rendered, heartbeat;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            tstate     <= T_RESET;
            run        <= 1'b0;
            clr        <= 1'b0;
            oled_rst_n <= 1'b0;
            rendered   <= 1'b0;
            heartbeat  <= 1'b0;
            front      <= 1'b0;
            px         <= 12'(X_MIN);
            py         <= 12'(Y_MIN);
            dir_x      <= 1'b1;
            dir_y      <= 1'b1;
        end else begin
            run <= 1'b0;
            clr <= 1'b0;

            if (frame_tick) heartbeat <= ~heartbeat;

            case (tstate)
                T_RESET:   tstate <= T_CLEAR;

                T_CLEAR:   begin clr <= 1'b1; tstate <= T_CLRWAIT; end
                T_CLRWAIT: if (!clr_busy && !clr) tstate <= T_RUN;

                T_RUN:     begin run <= 1'b1; tstate <= T_RUNWAIT; end

                T_RUNWAIT: if (idle && !run) begin
                    rendered <= 1'b1;
                    if (!oled_rst_n) begin
                        front      <= ~front;
                        oled_rst_n <= 1'b1;
                        tstate     <= T_CLEAR;
                    end else begin
                        tstate <= T_SWAP;
                    end
                end

                T_SWAP: if (frame_tick) begin
                    front <= ~front;

                    if (dir_x) begin
                        if (px >= 12'(X_MAX)) begin dir_x <= 1'b0; px <= px - 1'b1; end
                        else                        px    <= px + 1'b1;
                    end else begin
                        if (px <= 12'(X_MIN)) begin dir_x <= 1'b1; px <= px + 1'b1; end
                        else                        px    <= px - 1'b1;
                    end

                    if (dir_y) begin
                        if (py >= 12'(Y_MAX)) begin dir_y <= 1'b0; py <= py - 1'b1; end
                        else                        py    <= py + 1'b1;
                    end else begin
                        if (py <= 12'(Y_MIN)) begin dir_y <= 1'b1; py <= py + 1'b1; end
                        else                        py    <= py - 1'b1;
                    end

                    tstate <= T_CLEAR;
                end

                default: tstate <= T_RESET;
            endcase
        end
    end

    assign led[0] = ~nack;
    assign led[1] = ~rendered;
    assign led[2] = ~heartbeat;
    assign led[3] = ~unsupported;
    assign led[4] = ~oled_rst_n;
    assign led[5] = ~front;

endmodule
module timer (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        sel,
    input  logic [1:0]  addr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata,
    output logic        irq
);
    logic [31:0] tcnt, treld;
    logic        enable, auto_reload;
    logic [3:0]  prescale_sel;
    logic        tflag;

    logic [15:0] presc_cnt;
    logic        tick;

    assign tick = enable & (presc_cnt == ((16'd1 << prescale_sel) - 16'd1));

    always_ff @(posedge clk) begin
        if (!rst_n)          presc_cnt <= '0;
        else if (!enable)    presc_cnt <= '0;
        else if (tick)       presc_cnt <= '0;
        else                 presc_cnt <= presc_cnt + 1'b1;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            treld        <= 32'h0;
            enable       <= 1'b0;
            auto_reload  <= 1'b0;
            prescale_sel <= 4'h0;
            tflag        <= 1'b0;
        end else begin
            if (sel & we) begin
                case (addr)
                    2'd1: treld <= wdata;
                    2'd2: begin
                        enable       <= wdata[0];
                        auto_reload  <= wdata[1];
                        prescale_sel <= wdata[5:2];
                    end
                    2'd3: if (wdata[0]) tflag <= 1'b0;
                    default: ;
                endcase
            end

            if (enable & tick & (tcnt == 32'h0)) begin
                tflag <= 1'b1;
                if (!auto_reload) enable <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            tcnt <= 32'h0;
        end else if (sel & we & (addr == 2'd0)) begin
            tcnt <= wdata;
        end else if (enable & tick) begin
            if (tcnt == 32'h0) tcnt <= auto_reload ? treld : tcnt;
            else                tcnt <= tcnt - 1'b1;
        end
    end

    assign irq = tflag;

    always_comb begin
        case (addr)
            2'd0:    rdata = tcnt;
            2'd1:    rdata = treld;
            2'd2:    rdata = {26'h0, prescale_sel, auto_reload, enable};
            2'd3:    rdata = {31'h0, tflag};
            default: rdata = 32'h0;
        endcase
    end

endmodule
module intc (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        sel,
    input  logic [2:0]  addr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata,

    input  logic [15:0] src,

    input  logic [7:0]  pin_a_sync,
    input  logic [7:0]  pin_b_sync,
    input  logic [7:0]  pin_c_sync,
    input  logic [7:0]  pin_d_sync,

    output logic        irq_req,
    output logic [3:0]  irq_vector
);
    logic [15:0] imask;
    logic [15:0] ipend;
    logic [15:0] src_q;
    logic [3:0]  extcfg;
    logic [7:0]  pcmask_a, pcmask_b, pcmask_c, pcmask_d;

    logic [7:0] pa_q, pb_q, pc_q, pd_q;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            pa_q <= 8'h0; pb_q <= 8'h0; pc_q <= 8'h0; pd_q <= 8'h0;
        end else begin
            pa_q <= pin_a_sync; pb_q <= pin_b_sync;
            pc_q <= pin_c_sync; pd_q <= pin_d_sync;
        end
    end

    function automatic logic ext_event(input logic cur, input logic prev,
                                        input logic [1:0] cfg);
        case (cfg)
            2'b00:   ext_event = ~cur;
            2'b01:   ext_event = cur ^ prev;
            2'b10:   ext_event = ~cur &  prev;
            default: ext_event =  cur & ~prev;
        endcase
    endfunction

    wire int0_evt = ext_event(pin_c_sync[0], pc_q[0], extcfg[1:0]);
    wire int1_evt = ext_event(pin_c_sync[1], pc_q[1], extcfg[3:2]);

    wire int0_level = (extcfg[1:0] == 2'b00);
    wire int1_level = (extcfg[3:2] == 2'b00);

    wire pcint_evt = |((pin_a_sync ^ pa_q) & pcmask_a)
                   | |((pin_b_sync ^ pb_q) & pcmask_b)
                   | |((pin_c_sync ^ pc_q) & pcmask_c)
                   | |((pin_d_sync ^ pd_q) & pcmask_d);

    wire [15:0] src_all = { src[15:4], pcint_evt, int1_evt, int0_evt, src[0] };

    always_ff @(posedge clk) begin
        if (!rst_n) src_q <= 16'h0;
        else        src_q <= src_all;
    end
    wire [15:0] src_rise = src_all & ~src_q;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            imask    <= 16'h0;
            ipend    <= 16'h0;
            extcfg   <= 4'h0;
            pcmask_a <= 8'h0; pcmask_b <= 8'h0;
            pcmask_c <= 8'h0; pcmask_d <= 8'h0;
        end else begin
            if (sel & we) begin
                case (addr)
                    3'd0: imask    <= wdata[15:0];
                    3'd3: extcfg   <= wdata[3:0];
                    3'd4: pcmask_a <= wdata[7:0];
                    3'd5: pcmask_b <= wdata[7:0];
                    3'd6: pcmask_c <= wdata[7:0];
                    3'd7: pcmask_d <= wdata[7:0];
                    default: ;
                endcase
            end

            ipend <= (ipend & ~((sel & we & (addr == 3'd2)) ? wdata[15:0] : 16'h0))
                     | src_rise;
        end
    end

    logic [15:0] active_pend;
    always_comb begin
        active_pend        = ipend;
        if (int0_level) active_pend[1] = int0_evt;
        if (int1_level) active_pend[2] = int1_evt;
    end

    logic [15:0] active;
    assign active = active_pend & imask;

    always_comb begin
        irq_req    = |active;
        irq_vector = 4'h0;
        for (int i = 15; i >= 0; i--)
            if (active[i]) irq_vector = 4'(i);
    end

    always_comb begin
        case (addr)
            3'd0:    rdata = {16'h0, imask};
            3'd1:    rdata = {16'h0, active_pend};
            3'd3:    rdata = {28'h0, extcfg};
            3'd4:    rdata = {24'h0, pcmask_a};
            3'd5:    rdata = {24'h0, pcmask_b};
            3'd6:    rdata = {24'h0, pcmask_c};
            3'd7:    rdata = {24'h0, pcmask_d};
            default: rdata = 32'h0;
        endcase
    end

endmodule
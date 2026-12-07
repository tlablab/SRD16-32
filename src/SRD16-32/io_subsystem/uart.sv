module uart #(
    parameter int CLKDIV_RESET = 2813   // ~9600 baud at 27 MHz
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        sel,
    input  logic [1:0]  addr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata,
    input  logic        rx,
    output logic        tx,
    output logic         irq_rx,
    output logic         irq_tx
);
    logic [31:0] clkdiv;

    always_ff @(posedge clk) begin
        if (!rst_n)                              clkdiv <= CLKDIV_RESET[31:0];
        else if (sel & we & (addr == 2'd2))      clkdiv <= wdata;
    end

    typedef enum logic [1:0] { TX_IDLE, TX_START, TX_DATA, TX_STOP } tx_state_e;
    tx_state_e   tx_state;
    logic [31:0] tx_baud_cnt;
    logic [2:0]  tx_bit_idx;
    logic [7:0]  tx_shift;
    logic        tx_reg;
    logic        tx_busy;

    assign tx       = tx_reg;
    assign tx_busy  = (tx_state != TX_IDLE);
    assign irq_tx   = ~tx_busy;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            tx_state    <= TX_IDLE;
            tx_reg      <= 1'b1;
            tx_baud_cnt <= 32'h0;
            tx_bit_idx  <= 3'h0;
            tx_shift    <= 8'h0;
        end else begin
            case (tx_state)
                TX_IDLE: begin
                    tx_reg <= 1'b1;
                    if (sel & we & (addr == 2'd0) & ~tx_busy) begin
                        tx_shift    <= wdata[7:0];
                        tx_baud_cnt <= 32'h0;
                        tx_state    <= TX_START;
                    end
                end
                TX_START: begin
                    tx_reg <= 1'b0;
                    if (tx_baud_cnt == clkdiv - 1) begin
                        tx_baud_cnt <= 32'h0;
                        tx_bit_idx  <= 3'h0;
                        tx_state    <= TX_DATA;
                    end else tx_baud_cnt <= tx_baud_cnt + 1'b1;
                end
                TX_DATA: begin
                    tx_reg <= tx_shift[tx_bit_idx];
                    if (tx_baud_cnt == clkdiv - 1) begin
                        tx_baud_cnt <= 32'h0;
                        if (tx_bit_idx == 3'd7) tx_state   <= TX_STOP;
                        else                    tx_bit_idx <= tx_bit_idx + 1'b1;
                    end else tx_baud_cnt <= tx_baud_cnt + 1'b1;
                end
                TX_STOP: begin
                    tx_reg <= 1'b1;
                    if (tx_baud_cnt == clkdiv - 1) begin
                        tx_baud_cnt <= 32'h0;
                        tx_state    <= TX_IDLE;
                    end else tx_baud_cnt <= tx_baud_cnt + 1'b1;
                end
                default: tx_state <= TX_IDLE;
            endcase
        end
    end

    logic rx_s1, rx_s2;
    always_ff @(posedge clk) begin
        if (!rst_n) begin rx_s1 <= 1'b1; rx_s2 <= 1'b1; end
        else        begin rx_s1 <= rx;   rx_s2 <= rx_s1; end
    end

    typedef enum logic [1:0] { RX_IDLE, RX_START, RX_DATA, RX_STOP } rx_state_e;
    rx_state_e   rx_state;
    logic [31:0] rx_baud_cnt;
    logic [2:0]  rx_bit_idx;
    logic [7:0]  rx_shift, rx_data;
    logic        rx_valid;

    assign irq_rx = rx_valid;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            rx_state    <= RX_IDLE;
            rx_baud_cnt <= 32'h0;
            rx_bit_idx  <= 3'h0;
            rx_shift    <= 8'h0;
            rx_data     <= 8'h0;
            rx_valid    <= 1'b0;
        end else begin
            case (rx_state)
                RX_IDLE: begin
                    if (~rx_s2) begin
                        rx_baud_cnt <= 32'h0;
                        rx_state    <= RX_START;
                    end
                end
                RX_START: begin
                    if (rx_baud_cnt == (clkdiv >> 1) - 1) begin
                        rx_baud_cnt <= 32'h0;
                        if (~rx_s2) begin
                            rx_bit_idx <= 3'h0;
                            rx_state   <= RX_DATA;
                        end else begin
                            rx_state <= RX_IDLE;
                        end
                    end else rx_baud_cnt <= rx_baud_cnt + 1'b1;
                end
                RX_DATA: begin
                    if (rx_baud_cnt == clkdiv - 1) begin
                        rx_baud_cnt <= 32'h0;
                        rx_shift[rx_bit_idx] <= rx_s2;
                        if (rx_bit_idx == 3'd7) rx_state   <= RX_STOP;
                        else                    rx_bit_idx <= rx_bit_idx + 1'b1;
                    end else rx_baud_cnt <= rx_baud_cnt + 1'b1;
                end
                RX_STOP: begin
                    if (rx_baud_cnt == clkdiv - 1) begin
                        rx_data  <= rx_shift;
                        rx_valid <= 1'b1;
                        rx_state <= RX_IDLE;
                    end else rx_baud_cnt <= rx_baud_cnt + 1'b1;
                end
                default: rx_state <= RX_IDLE;
            endcase

            if (sel & ~we & (addr == 2'd0)) rx_valid <= 1'b0;
        end
    end

    always_comb begin
        case (addr)
            2'd0:    rdata = {24'h0, rx_data};
            2'd1:    rdata = {30'h0, rx_valid, ~tx_busy};
            2'd2:    rdata = clkdiv;
            default: rdata = 32'h0;
        endcase
    end

endmodule
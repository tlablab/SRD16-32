module io_subsystem
    import gpu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic        we,
    input  logic        req,
    output logic [31:0] rdata,
    output logic        ready,

    input  logic        uart_rx,
    output logic        uart_tx,

    input  logic [7:0]  pin_in_a,
    output logic [7:0]  pin_out_a,
    output logic [7:0]  pin_oe_a,
    input  logic [7:0]  pin_in_b,
    output logic [7:0]  pin_out_b,
    output logic [7:0]  pin_oe_b,
    input  logic [7:0]  pin_in_c,
    output logic [7:0]  pin_out_c,
    output logic [7:0]  pin_oe_c,
    input  logic [7:0]  pin_in_d,
    output logic [7:0]  pin_out_d,
    output logic [7:0]  pin_oe_d,

    // GPU
    output logic        gpu_run,
    output logic        gpu_clr,
    output logic        gpu_target,
    input  logic        gpu_idle,
    input  logic        gpu_clr_busy,
    input  logic        gpu_unsupported,
    input  logic        gpu_frame_tick,
    input  logic [15:0] cmd_addr,
    input  logic        cmd_re,
    output logic [31:0] cmd_data,

    output logic        irq_req,
    output logic [3:0]  irq_vector
);
    logic        sel_gpio, sel_intc, sel_timer0, sel_timer1, sel_uart, sel_gpu;
    logic [31:0] gpio_rdata, intc_rdata, timer0_rdata, timer1_rdata;
    logic [31:0] uart_rdata, gpu_rdata;
    logic [31:0] bus_rdata;
    logic        bus_ready, gpu_ready;
    logic [7:0]  pin_sync_a, pin_sync_b, pin_sync_c, pin_sync_d;

    logic        timer0_irq, timer1_irq, uart_irq_rx, uart_irq_tx;
    logic [15:0] irq_src;

    mmio_bus u_mmio (
        .addr         (addr),
        .wdata        (wdata),
        .we           (we),
        .req          (req),
        .rdata        (bus_rdata),
        .ready        (bus_ready),
        .sel_gpio     (sel_gpio),
        .sel_intc     (sel_intc),
        .sel_timer0   (sel_timer0),
        .sel_timer1   (sel_timer1),
        .sel_uart     (sel_uart),
        .sel_gpu      (sel_gpu),
        .gpio_rdata   (gpio_rdata),
        .intc_rdata   (intc_rdata),
        .timer0_rdata (timer0_rdata),
        .timer1_rdata (timer1_rdata),
        .uart_rdata   (uart_rdata),
        .gpu_rdata    (gpu_rdata)
    );

    gpio u_gpio (
        .clk        (clk),
        .rst_n      (rst_n),
        .sel        (sel_gpio),
        .addr       (addr[5:2]),
        .wdata      (wdata),
        .we         (we),
        .rdata      (gpio_rdata),
        .pin_in_a   (pin_in_a),  .pin_out_a (pin_out_a), .pin_oe_a (pin_oe_a),
        .pin_in_b   (pin_in_b),  .pin_out_b (pin_out_b), .pin_oe_b (pin_oe_b),
        .pin_in_c   (pin_in_c),  .pin_out_c (pin_out_c), .pin_oe_c (pin_oe_c),
        .pin_in_d   (pin_in_d),  .pin_out_d (pin_out_d), .pin_oe_d (pin_oe_d),
        .pin_sync_a (pin_sync_a), .pin_sync_b (pin_sync_b),
        .pin_sync_c (pin_sync_c), .pin_sync_d (pin_sync_d)
    );

    timer u_timer0 (
        .clk   (clk), .rst_n (rst_n),
        .sel   (sel_timer0), .addr (addr[3:2]),
        .wdata (wdata), .we (we), .rdata (timer0_rdata),
        .irq   (timer0_irq)
    );

    timer u_timer1 (
        .clk   (clk), .rst_n (rst_n),
        .sel   (sel_timer1), .addr (addr[3:2]),
        .wdata (wdata), .we (we), .rdata (timer1_rdata),
        .irq   (timer1_irq)
    );

    uart u_uart (
        .clk    (clk), .rst_n (rst_n),
        .sel    (sel_uart), .addr (addr[3:2]),
        .wdata  (wdata), .we (we), .rdata (uart_rdata),
        .rx     (uart_rx), .tx (uart_tx),
        .irq_rx (uart_irq_rx), .irq_tx (uart_irq_tx)
    );

    assign irq_src = { 6'h0,
                        uart_irq_tx, 
                        uart_irq_rx,
                        gpu_frame_tick,
                        gpu_idle,
                        timer1_irq,
                        timer0_irq,
                        3'h0,
                        1'b0 };

    intc u_intc (
        .clk        (clk), .rst_n (rst_n),
        .sel        (sel_intc), .addr (addr[4:2]),
        .wdata      (wdata), .we (we), .rdata (intc_rdata),
        .src        (irq_src),
        .pin_a_sync (pin_sync_a), .pin_b_sync (pin_sync_b),
        .pin_c_sync (pin_sync_c), .pin_d_sync (pin_sync_d),
        .irq_req    (irq_req),
        .irq_vector (irq_vector)
    );

    gpu_mmio #(.CMD_WORDS(256)) u_gpu (
        .clk             (clk),
        .rst_n           (rst_n),
        .sel             (sel_gpu),
        .addr            (addr),
        .wdata           (wdata),
        .we              (we),
        .req             (req),
        .rdata           (gpu_rdata),
        .ready           (gpu_ready),
        .gpu_run         (gpu_run),
        .gpu_clr         (gpu_clr),
        .gpu_target      (gpu_target),
        .gpu_idle        (gpu_idle),
        .gpu_clr_busy    (gpu_clr_busy),
        .gpu_unsupported (gpu_unsupported),
        .gpu_frame_tick  (gpu_frame_tick),
        .cmd_addr        (cmd_addr),
        .cmd_re          (cmd_re),
        .cmd_data        (cmd_data)
    );

    always_ff @(posedge clk) begin
        if (!rst_n) rdata <= 32'h0;
        else        rdata <= bus_rdata;
    end
    assign ready = bus_ready;
endmodule
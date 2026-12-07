module srd16_top (
    input  logic       clk_in,
    input  logic       rst_n_in,
    output logic [5:0] led
);

    localparam bit LED_ACTIVE_LOW = 1'b1;

    logic clk, rst_n, locked;

    logic [31:0] imem_addr, imem_rdata;
    logic        imem_re;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic        dmem_we, dmem_req, dmem_ready;

    logic [31:0] mmio_addr, mmio_wdata, mmio_rdata;
    logic        mmio_we, mmio_req, mmio_ready;

    logic [7:0]  gpio_out_val;
    logic        uart_tx_nc;
    logic        irq;

    clk_rst_unit u_clkrst (
        .clk_in   (clk_in),
        .rst_n_in (rst_n_in),
        .clk      (clk),
        .rst_n    (rst_n),
        .locked   (locked)
    );

    srd16_core u_core (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_re    (imem_re),
        .imem_rdata (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_req   (dmem_req),
        .dmem_rdata (dmem_rdata),
        .dmem_ready (dmem_ready)
    );

    memory_subsystem u_mem (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_re    (imem_re),
        .imem_rdata (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_req   (dmem_req),
        .dmem_rdata (dmem_rdata),
        .dmem_ready (dmem_ready),
        .mmio_addr  (mmio_addr),
        .mmio_wdata (mmio_wdata),
        .mmio_we    (mmio_we),
        .mmio_req   (mmio_req),
        .mmio_rdata (mmio_rdata),
        .mmio_ready (mmio_ready)
    );

    io_subsystem u_io (
        .clk      (clk),
        .rst_n    (rst_n),
        .addr     (mmio_addr),
        .wdata    (mmio_wdata),
        .we       (mmio_we),
        .req      (mmio_req),
        .rdata    (mmio_rdata),
        .ready    (mmio_ready),
        .uart_rx  (1'b1),
        .uart_tx  (uart_tx_nc),
        .gpio_in  (8'h00),
        .gpio_out (gpio_out_val),
        .irq      (irq)
    );

    assign led = LED_ACTIVE_LOW ? ~gpio_out_val[5:0] : gpio_out_val[5:0];

endmodule
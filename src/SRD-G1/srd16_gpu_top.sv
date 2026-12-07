module srd16_gpu_top
    import gpu_pkg::*;
(
    input  logic       clk_in,
    input  logic       rst_n_in,
    inout  wire        oled_scl,
    inout  wire        oled_sda,
    inout  wire        oled2_scl,
    inout  wire        oled2_sda,
    input  logic       uart_rx_pin,
    output logic       uart_tx_pin,

    inout  wire [7:0]  gpio_a,
    inout  wire [7:0]  gpio_b,
    inout  wire [7:0]  gpio_c,
    inout  wire [7:0]  gpio_d,

    output logic [5:0] led
);
    logic clk, rst_n, locked;

    clk_rst_unit u_clkrst (
        .clk_in   (clk_in),
        .rst_n_in (rst_n_in),
        .clk      (clk),
        .rst_n    (rst_n),
        .locked   (locked)
    );

    logic [31:0] imem_addr, imem_rdata;
    logic        imem_re;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic        dmem_we, dmem_req, dmem_ready;
    logic [3:0]  dmem_be;

    logic [31:0] mmio_addr, mmio_wdata, mmio_rdata;
    logic        mmio_we, mmio_req, mmio_ready;

    logic        gpu_run, gpu_clr;
    logic        gpu_idle, gpu_clr_busy, gpu_unsupported;
    logic [15:0] cmd_addr;
    logic        cmd_re;
    logic [31:0] cmd_data;

    logic [XW-1:0] rx;
    logic [YW-1:0] ry;
    logic          rpix;
    logic          frame_tick, nack;
    logic [XW-1:0] rx1;
    logic [YW-1:0] ry1;
    logic          rpix1;
    logic          frame_tick1, nack1;
    logic          gpu_target;

    logic [7:0]  pin_in_a, pin_out_a, pin_oe_a;
    logic [7:0]  pin_in_b, pin_out_b, pin_oe_b;
    logic [7:0]  pin_in_c, pin_out_c, pin_oe_c;
    logic [7:0]  pin_in_d, pin_out_d, pin_oe_d;

    logic        irq_req;
    logic [3:0]  irq_vector;

    srd16_core u_core (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_re    (imem_re),
        .imem_rdata (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_be    (dmem_be),
        .dmem_req   (dmem_req),
        .dmem_rdata (dmem_rdata),
        .dmem_ready (dmem_ready),
        .irq_req    (irq_req),
        .irq_vector (irq_vector)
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
        .dmem_be    (dmem_be),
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
        .clk             (clk),
        .rst_n           (rst_n),
        .addr            (mmio_addr),
        .wdata           (mmio_wdata),
        .we              (mmio_we),
        .req             (mmio_req),
        .rdata           (mmio_rdata),
        .ready           (mmio_ready),
        .uart_rx         (uart_rx_pin),
        .uart_tx         (uart_tx_pin),
        .pin_in_a        (pin_in_a), .pin_out_a (pin_out_a), .pin_oe_a (pin_oe_a),
        .pin_in_b        (pin_in_b), .pin_out_b (pin_out_b), .pin_oe_b (pin_oe_b),
        .pin_in_c        (pin_in_c), .pin_out_c (pin_out_c), .pin_oe_c (pin_oe_c),
        .pin_in_d        (pin_in_d), .pin_out_d (pin_out_d), .pin_oe_d (pin_oe_d),
        .gpu_run         (gpu_run),
        .gpu_clr         (gpu_clr),
        .gpu_target      (gpu_target),
        .gpu_idle        (gpu_idle),
        .gpu_clr_busy    (gpu_clr_busy),
        .gpu_unsupported (gpu_unsupported),
        .gpu_frame_tick  (frame_tick),
        .cmd_addr        (cmd_addr),
        .cmd_re          (cmd_re),
        .cmd_data        (cmd_data),
        .irq_req         (irq_req),
        .irq_vector      (irq_vector)
    );

    typedef enum logic [1:0] { SW_IDLE, SW_STARTING, SW_BUSY, SW_READY } sw_e;
    sw_e  sw;
    logic front;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            front <= 1'b0;
            sw    <= SW_IDLE;
        end else begin
            case (sw)
                SW_IDLE:     if (gpu_run)   sw <= SW_STARTING;
                SW_STARTING: if (!gpu_idle) sw <= SW_BUSY;
                SW_BUSY:     if (gpu_idle)  sw <= SW_READY;
                SW_READY:    if (frame_tick) begin
                                 front <= ~front;
                                 sw    <= SW_IDLE;
                             end
                default:     sw <= SW_IDLE;
            endcase
        end
    end

    raster_core u_gpu (
        .clk         (clk),
        .rst_n       (rst_n),
        .run         (gpu_run),
        .idle        (gpu_idle),
        .unsupported (gpu_unsupported),
        .cmd_addr    (cmd_addr),
        .cmd_re      (cmd_re),
        .cmd_data    (cmd_data),
        .target      (gpu_target),
        .clr         (gpu_clr),
        .clr_busy    (gpu_clr_busy),
        .wbank       (~front),
        .rbank       (front),
        .rx          (rx),
        .ry          (ry),
        .rpix        (rpix),
        .wbank1      (1'b0),
        .rbank1      (1'b0),
        .rx1         (rx1),
        .ry1         (ry1),
        .rpix1       (rpix1)
    );

    oled_i2c #(
        .CLK_HZ  (27_000_000),
        .I2C_HZ  (400_000),
        .I2C_ADDR(7'h3C)
    ) u_oled (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx         (rx),
        .ry         (ry),
        .rpix       (rpix),
        .scl        (oled_scl),
        .sda        (oled_sda),
        .frame_tick (frame_tick),
        .nack       (nack)
    );

    oled_i2c #(
        .CLK_HZ  (27_000_000),
        .I2C_HZ  (400_000),
        .I2C_ADDR(7'h3C)
    ) u_oled2 (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx         (rx1),
        .ry         (ry1),
        .rpix       (rpix1),
        .scl        (oled2_scl),
        .sda        (oled2_sda),
        .frame_tick (frame_tick1),
        .nack       (nack1)
    );

    assign led = ~pin_out_a[5:0];

    genvar gi;
    generate
        for (gi = 0; gi < 8; gi++) begin : g_pads
            assign gpio_a[gi] = pin_oe_a[gi] ? pin_out_a[gi] : 1'bz;
            assign gpio_b[gi] = pin_oe_b[gi] ? pin_out_b[gi] : 1'bz;
            assign gpio_c[gi] = pin_oe_c[gi] ? pin_out_c[gi] : 1'bz;
            assign gpio_d[gi] = pin_oe_d[gi] ? pin_out_d[gi] : 1'bz;
        end
    endgenerate

    assign pin_in_a = gpio_a;
    assign pin_in_b = gpio_b;
    assign pin_in_c = gpio_c;
    assign pin_in_d = {front, nack | nack1, gpu_unsupported, gpu_idle, gpio_d[3:0]};

endmodule
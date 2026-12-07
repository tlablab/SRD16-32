module memory_subsystem #(
    parameter int IMEM_ADDR_BITS = 14,
    parameter int DMEM_ADDR_BITS = 13,
    parameter int MMIO_BIT       = 13
)(
    input  logic        clk,
    input  logic        rst_n,

    input  logic [31:0] imem_addr,
    input  logic        imem_re,
    output logic [31:0] imem_rdata,

    input  logic [31:0] dmem_addr,
    input  logic [31:0] dmem_wdata,
    input  logic        dmem_we,
    input  logic [3:0]  dmem_be,
    input  logic        dmem_req,
    output logic [31:0] dmem_rdata,
    output logic        dmem_ready,

    output logic [31:0] mmio_addr,
    output logic [31:0] mmio_wdata,
    output logic        mmio_we,
    output logic        mmio_req,
    input  logic [31:0] mmio_rdata,
    input  logic        mmio_ready
);
    logic        sel_ram, sel_mmio;
    logic [31:0] ram_addr, ram_wdata, ram_rdata;
    logic        ram_we;
    logic [3:0]  ram_be;

    imem #(.ADDR_BITS(IMEM_ADDR_BITS)) u_imem (
        .clk   (clk),
        .re    (imem_re),
        .addr  (imem_addr),
        .rdata (imem_rdata)
    );

    addr_decoder #(.MMIO_BIT(MMIO_BIT)) u_decode (
        .addr     (dmem_addr),
        .sel_ram  (sel_ram),
        .sel_mmio (sel_mmio)
    );

    bus_mux u_bus (
        .clk        (clk),
        .rst_n      (rst_n),
        .sel_mmio   (sel_mmio),
        .core_addr  (dmem_addr),
        .core_wdata (dmem_wdata),
        .core_we    (dmem_we),
        .core_be    (dmem_be),
        .core_req   (dmem_req),
        .core_rdata (dmem_rdata),
        .core_ready (dmem_ready),
        .ram_addr   (ram_addr),
        .ram_wdata  (ram_wdata),
        .ram_we     (ram_we),
        .ram_be     (ram_be),
        .ram_rdata  (ram_rdata),
        .mmio_addr  (mmio_addr),
        .mmio_wdata (mmio_wdata),
        .mmio_we    (mmio_we),
        .mmio_req   (mmio_req),
        .mmio_rdata (mmio_rdata),
        .mmio_ready (mmio_ready)
    );

    dmem #(.ADDR_BITS(DMEM_ADDR_BITS)) u_dmem (
        .clk   (clk),
        .addr  (ram_addr),
        .wdata (ram_wdata),
        .we    (ram_we),
        .be    (ram_be),
        .rdata (ram_rdata)
    );

    wire _unused_sel_ram = sel_ram;

endmodule
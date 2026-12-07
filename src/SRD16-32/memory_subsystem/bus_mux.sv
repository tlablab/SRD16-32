module bus_mux (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        sel_mmio,

    input  logic [31:0] core_addr,
    input  logic [31:0] core_wdata,
    input  logic        core_we,
    input  logic [3:0]  core_be,
    input  logic        core_req,
    output logic [31:0] core_rdata,
    output logic        core_ready,

    output logic [31:0] ram_addr,
    output logic [31:0] ram_wdata,
    output logic        ram_we,
    output logic [3:0]  ram_be,
    input  logic [31:0] ram_rdata,

    output logic [31:0] mmio_addr,
    output logic [31:0] mmio_wdata,
    output logic        mmio_we,
    output logic        mmio_req,
    input  logic [31:0] mmio_rdata,
    input  logic        mmio_ready
);
    assign ram_addr   = core_addr;
    assign ram_wdata  = core_wdata;
    assign ram_we     = core_req & core_we & ~sel_mmio;
    assign ram_be     = core_be;

    assign mmio_addr  = core_addr;
    assign mmio_wdata = core_wdata;
    assign mmio_we    = core_req & core_we &  sel_mmio;
    assign mmio_req   = core_req &            sel_mmio;

    assign core_ready = sel_mmio ? mmio_ready : 1'b1;

    logic sel_mmio_q;
    always_ff @(posedge clk) begin
        if (!rst_n) sel_mmio_q <= 1'b0;
        else        sel_mmio_q <= sel_mmio;
    end
    assign core_rdata = sel_mmio_q ? mmio_rdata : ram_rdata;

endmodule
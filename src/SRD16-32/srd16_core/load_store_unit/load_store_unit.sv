module load_store_unit (
    input logic  [31:0] addr,
    input logic  [31:0] wdata,
    input  logic        mem_read, mem_write,
    input  logic [1:0]  mem_size,
    output logic [31:0] dmem_addr, dmem_wdata,
    output logic        dmem_we,
    output logic [3:0]  dmem_be,
    output logic        dmem_req,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_ready,
    output logic [31:0] load_data,
    output logic        misaligned,
    output logic        stall
);

    assign stall = (mem_read | mem_write) & ~dmem_ready;
    
    mem_port u_mp (
        .addr(addr),
        .wdata(wdata),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_size(mem_size),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_we(dmem_we),
        .dmem_be(dmem_be),
        .dmem_req(dmem_req),
        .dmem_rdata(dmem_rdata),
        .dmem_ready(dmem_ready),
        .load_data(load_data)
    );
    
    align_check u_ac (
        .addr(addr),
        .mem_size(mem_size),
        .misaligned(misaligned)
    );


endmodule
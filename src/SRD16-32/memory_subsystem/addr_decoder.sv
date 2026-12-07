module addr_decoder #(
    parameter int MMIO_BIT = 13
)(
    input  logic [31:0] addr,
    output logic        sel_ram,
    output logic        sel_mmio
);
    assign sel_mmio = addr[MMIO_BIT];
    assign sel_ram  = ~addr[MMIO_BIT];
endmodule
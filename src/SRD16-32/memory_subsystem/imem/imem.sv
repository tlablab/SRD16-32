`include "srd16_prog.svh"

module imem #(
    parameter int ADDR_BITS = 14        // 2^14 = 16 KB
)(
    input  logic        clk,
    input  logic        re,
    input  logic [31:0] addr,
    output logic [31:0] rdata
);

    localparam int WORDS = 1 << (ADDR_BITS - 2);

    logic [31:0] mem [0:WORDS-1];

    initial begin
        $readmemh(`SRD16_IMEM_FILE, mem);
    end

    always_ff @(posedge clk) begin
        if (re) rdata <= mem[addr[ADDR_BITS-1:2]];
    end

endmodule
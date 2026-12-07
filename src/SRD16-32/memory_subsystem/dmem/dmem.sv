`include "srd16_prog.svh"

module dmem #(
    parameter int ADDR_BITS = 13        // 2^13 = 8 KB
)(
    input  logic        clk,
    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic        we,
    input  logic [3:0]  be,
    output logic [31:0] rdata
);
    localparam int WORDS = 1 << (ADDR_BITS - 2);

    logic [31:0] mem [0:WORDS-1];

    initial begin
        if (`SRD16_DMEM_FILE != "") $readmemh(`SRD16_DMEM_FILE, mem);
    end

    always_ff @(posedge clk) begin
        if (we) begin
            if (be[0]) mem[addr[ADDR_BITS-1:2]][ 7: 0] <= wdata[ 7: 0];
            if (be[1]) mem[addr[ADDR_BITS-1:2]][15: 8] <= wdata[15: 8];
            if (be[2]) mem[addr[ADDR_BITS-1:2]][23:16] <= wdata[23:16];
            if (be[3]) mem[addr[ADDR_BITS-1:2]][31:24] <= wdata[31:24];
        end
        rdata <= mem[addr[ADDR_BITS-1:2]];
    end

endmodule
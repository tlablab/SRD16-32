module regfile_array #(
    parameter bit WRITE_FIRST = 1'b0
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic [3:0]  raddr1, raddr2, waddr,
    input  logic [31:0] wdata,
    input  logic        we,
    output logic [31:0] rdata1, rdata2
);
 
    logic [15:0][31:0] regs;
 
    generate
        if (WRITE_FIRST) begin : g_write_first
            assign rdata1 = (we && (waddr == raddr1) && (waddr != 0)) ? wdata : regs[raddr1];
            assign rdata2 = (we && (waddr == raddr2) && (waddr != 0)) ? wdata : regs[raddr2];
        end else begin : g_read_first
            assign rdata1 = regs[raddr1];
            assign rdata2 = regs[raddr2];
        end
    endgenerate
 
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) regs <= '0;
        else if (we && (waddr != 0)) regs[waddr] <= wdata;
    end
 
endmodule
module zero_guard (
    input logic [3:0] raddr1, raddr2, waddr,
    input logic we_in,
    input logic [31:0] array_rdata1, array_rdata2,
    output logic [31:0] rdata1, rdata2,
    output logic we_out
);
    
    assign rdata1 = (raddr1 == 4'b0) ? 32'b0 : array_rdata1;
    assign rdata2 = (raddr2 == 4'b0) ? 32'b0 : array_rdata2;
    assign we_out = (waddr == 4'b0) ? 1'b0 : we_in;

endmodule
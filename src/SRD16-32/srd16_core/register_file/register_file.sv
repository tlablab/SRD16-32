module register_file #(
    parameter bit WRITE_FIRST = 1'b0
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic [3:0]  raddr1, raddr2,
    output logic [31:0] rdata1, rdata2,
    input  logic [3:0]  waddr,
    input  logic        we,
    input  logic [31:0] wdata
);
    logic [31:0] array_rdata1, array_rdata2;
    logic        array_we;

    zero_guard u_guard (
        .raddr1 (raddr1), .raddr2 (raddr2), .waddr (waddr),
        .we_in  (we),
        .array_rdata1 (array_rdata1), .array_rdata2 (array_rdata2),
        .rdata1 (rdata1), .rdata2 (rdata2),
        .we_out (array_we)
    );

    regfile_array #(.WRITE_FIRST(WRITE_FIRST)) u_array (
        .clk (clk), .rst_n (rst_n),
        .raddr1 (raddr1), .raddr2 (raddr2), .waddr (waddr),
        .wdata (wdata), .we (array_we),
        .rdata1 (array_rdata1), .rdata2 (array_rdata2)
    );
endmodule
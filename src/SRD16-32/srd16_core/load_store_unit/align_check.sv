module align_check (
    input  logic [31:0] addr,
    input  logic [1:0]  mem_size,
    output logic        misaligned
);
    always_comb begin
        unique case (mem_size)
            2'b01:   misaligned = 1'b0;
            2'b10:   misaligned = addr[0];
            default: misaligned = |addr[1:0];
        endcase
    end
endmodule
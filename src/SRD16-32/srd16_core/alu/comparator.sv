module comparator #(

)(
    input logic [31:0] a, b,
    input logic unsigned_cmp, // 1 SLTU, 0 SLT
    output logic lt
);

    always_comb begin
        unique case (unsigned_cmp)
            1'b0: lt = $signed(a) < $signed(b);
            1'b1: lt = a < b;
            default: lt = 1'b0;
        endcase
    end

endmodule
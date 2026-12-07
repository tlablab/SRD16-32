module logic_unit #(

)(
    input logic [31:0] a, b,
    input logic [1:0] op,
    output logic [31:0] y
);

    always_comb
        unique case (op)
            2'b00: y = a & b;
            2'b01: y = a | b;
            2'b10: y = a ^ b;
            default: y = '0;
        endcase

endmodule

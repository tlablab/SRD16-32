module barrel_shifter #(

)(
    input logic [31:0] a,
    input logic [4:0] shamt,
    input logic dir, // 0 SLL, 1 SRL/SRA
    input logic arith, // 1 SRA
    output logic [31:0] y
);

    always_comb
        unique case ({dir,arith})
            2'b00: y = a << shamt;
            2'b10: y = a >> shamt;
            2'b11: y = $signed(a) >>> shamt;
            default: y = a << shamt;
        endcase

endmodule
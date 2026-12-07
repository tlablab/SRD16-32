module result_mux (
    input  logic [4:0]  alu_op,
    input  logic [31:0] sum,           // adder_subtractor  (ADD, SUB)
    input  logic [31:0] logic_y,       // logic_unit        (AND, OR, XOR)
    input  logic [31:0] shift_y,       // barrel_shifter    (SLL, SRL, SRA)
    input  logic        lt,            // comparator        (SLT, SLTU)
    input  logic [31:0] muldiv_result, // mul/div           (0x10-0x17)
    output logic [31:0] result
);
    logic [31:0] slt_val;
    assign slt_val = {31'b0, lt};

    always_comb begin
        unique casez (alu_op)
            5'b1????:            result = muldiv_result;  // MUL..REMU
            5'b00000, 5'b00001:  result = sum;            // ADD, SUB
            5'b00010, 5'b00011,
            5'b00100:            result = logic_y;        // AND, OR, XOR
            5'b00101, 5'b00110,
            5'b00111:            result = shift_y;        // SLL, SRL, SRA
            5'b01000, 5'b01001:  result = slt_val;        // SLT, SLTU
            default:             result = sum;
        endcase
    end
endmodule
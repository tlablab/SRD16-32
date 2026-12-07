module alu (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [31:0] a, b,
    input  logic [31:0] muldiv_a, muldiv_b,
    input  logic [4:0]  alu_op,
    input  logic        start,
    output logic [31:0] result,
    output logic        busy
);

    logic [31:0] sum, logic_y, shift_y, muldiv_result;
    logic        lt;

    logic        sub, dir, arith, unsigned_cmp;
    logic [1:0]  logic_op;

    logic        mul_start, div_start, mul_done, div_done;
    logic        sign_a, sign_b, div_signed;
    logic [63:0] product;
    logic [31:0] quotient, remainder;

    assign sub          = (alu_op == 5'b00001); // SUB
    assign dir          = (alu_op == 5'b00110) || (alu_op == 5'b00111); // SRL, SRA
    assign arith        = (alu_op == 5'b00111); // SRA
    assign unsigned_cmp = (alu_op == 5'b01001); // SLTU

    always_comb begin
        unique case (alu_op)
            5'b00010: logic_op = 2'b00; // AND
            5'b00011: logic_op = 2'b01; // OR
            5'b00100: logic_op = 2'b10; // XOR
            default : logic_op = 2'b00;
        endcase
    end

    adder_subtractor u_addsub (
        .a(a), .b(b), .sub(sub),
        .sum(sum), .cout()
    );

    logic_unit u_logic (
        .a(a), .b(b), .op(logic_op),
        .y(logic_y)
    );

    barrel_shifter u_shift (
        .a(a), .shamt(b[4:0]), .dir(dir), .arith(arith),
        .y(shift_y)
    );

    comparator u_cmp (
        .a(a), .b(b), .unsigned_cmp(unsigned_cmp),
        .lt(lt)
    );

    multiplier u_mul (
        .clk(clk), .rst_n(rst_n),
        .a(muldiv_a), .b(muldiv_b),
        .sign_a(sign_a), .sign_b(sign_b), .start(mul_start),
        .product(product), .done(mul_done)
    );

    divider u_div (
        .clk(clk), .rst_n(rst_n),
        .a(muldiv_a), .b(muldiv_b),
        .is_signed(div_signed), .start(div_start),
        .quotient(quotient), .remainder(remainder), .done(div_done)
    );

    muldiv_ctrl u_muldiv (
        .clk(clk), .rst_n(rst_n),
        .alu_op(alu_op), .start(start),
        .mul_done(mul_done), .div_done(div_done),
        .product(product), .quotient(quotient), .remainder(remainder),
        .mul_start(mul_start), .div_start(div_start),
        .sign_a(sign_a), .sign_b(sign_b), .div_signed(div_signed),
        .busy(busy), .result(muldiv_result)
    );

    result_mux u_mux (
        .alu_op(alu_op),
        .sum(sum), .logic_y(logic_y), .shift_y(shift_y),
        .lt(lt), .muldiv_result(muldiv_result),
        .result(result)
    );

endmodule
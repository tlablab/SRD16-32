module multiplier (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [31:0] a, b,
    input  logic        sign_a, sign_b,
    input  logic        start,
    output logic [63:0] product,
    output logic        done
);

    logic signed [32:0] a_ext, b_ext;
    logic signed [65:0] prod_full;

    assign a_ext     = {sign_a & a[31], a};
    assign b_ext     = {sign_b & b[31], b};
    assign prod_full = a_ext * b_ext;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            product <= '0;
            done    <= 1'b0;
        end else begin
            done <= start;
            if (start) product <= prod_full[63:0];
        end
    end

endmodule
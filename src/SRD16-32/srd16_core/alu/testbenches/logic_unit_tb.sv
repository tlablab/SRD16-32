`timescale 1ns/1ps

module logic_unit_tb;

    logic clk;
    logic [31:0] a, b;
    logic [1:0] op;
    logic [31:0] y;

    initial clk = '0;
    always #5 clk = ~clk;
    
    integer errors = 0;
    integer tests = 0;
    
    logic_unit dut (
        .a(a), .b(b),
        .op(op),
        .y(y)
    );
    
    function automatic logic [31:0] y_expected (
        logic [31:0] xa, xb,
        logic [1:0] xop
    );
        case (xop)
            2'b00: y_expected = xa & xb;
            2'b01: y_expected = xa | xb;
            2'b10: y_expected = xa ^ xb;
            default: y_expected = '0;
        endcase
    endfunction
    
    initial begin
        repeat(100000) begin
            a = $urandom;
            b = $urandom;
            op = $urandom;
            
            #1;
            tests++;
            
            if (y !== y_expected(a,b,op)) begin
                errors++;
                $error("Mismatch a=%h b=%h op=%h expected=%h got=%h",
                a,b,op,y_expected(a,b,op),y
                );
            end
        end
        
        $display("Tests: %0d  Errors: %0d", tests, errors);
        $stop;
    end
    
endmodule
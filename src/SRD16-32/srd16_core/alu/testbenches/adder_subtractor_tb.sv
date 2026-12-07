`timescale 1ns/1ps

module adder_subtractor_tb;

    logic clk;
    logic [31:0] a,b;
    logic sub;
    logic [31:0] sum;
    logic cout;
    
    integer errors = 0;
    integer tests = 0;
    
    adder_subtractor dut (
        .a(a), .b(b),
        .sub(sub),
        .sum(sum),
        .cout(cout)
    );
    
    initial clk = '0;
    always #5 clk = ~clk;
    
    function automatic logic [32:0] result_expected (
        logic [31:0] xa,xb, logic xsub
    );
        result_expected = {1'b0, xa} + {1'b0, (xb ^ {32{xsub}})} + xsub;
    endfunction
    
    initial begin
        repeat(100000) begin
            a = $urandom;
            b = $urandom;
            sub = $urandom;
            
            tests++;
            #1;
            
            if({cout,sum} !== result_expected(a,b,sub)) begin
                errors++;
                $error("a=%h b=%h sub=%h expected=%h got=%h", a, b, sub, result_expected(a,b,sub), {cout,sum});
            end
        end
    
        $display("Tests: %d Errors: %d", tests, errors);
        $stop;
    end
endmodule
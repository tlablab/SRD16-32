`timescale 1ns/1ps

module comparator_tb;

    logic clk;
    logic [31:0] a, b;
    logic unsigned_cmp; // 1 SLTU, 0 SLT
    logic lt;
    
    integer errors = 0;
    integer tests  = 0;
    
    comparator dut (
        .a(a),
        .b(b),
        .unsigned_cmp(unsigned_cmp),
        .lt(lt)
    );
    
    initial clk = 1'b0;
    always #5 clk = ~clk;
    
    function automatic logic lt_expected (
            logic [31:0] xa,xb,
            logic xunsigned_cmp
        );
        unique case (xunsigned_cmp)
            1'b0: lt_expected = $signed(xa) < $signed(xb);
            1'b1: lt_expected = xa < xb;
            default: lt_expected = 1'b0;
        endcase
    endfunction
    
    initial begin
        repeat(10000) begin
            a = $urandom;
            b = $urandom;
            unsigned_cmp = $urandom;
            
            #1;
            tests++;
            
            if(lt !== lt_expected(a,b,unsigned_cmp)) begin
                errors++;
                $error("Mismatch: a=%h b=%h unsigned_cmp=%h expected=%h got=%h",
                       a, b, unsigned_cmp,
                       lt_expected(a,b,unsigned_cmp),
                       lt);
            end
        end
        
        $display("Tests: %0d  Errors: %0d", tests, errors);
        $stop;
    end
    
endmodule
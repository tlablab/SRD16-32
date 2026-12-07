`timescale 1ns/1ps

module barrel_shifter_tb;
    
    logic clk;
    logic [31:0] a;
    logic [4:0] shamt;
    logic dir; // 0 SLL, 1 SRL/SRA
    logic arith; // 1 SRA
    logic [31:0] y;
    
    integer errors = 0;
    integer tests  = 0;

    barrel_shifter dut (
        .a(a),
        .shamt(shamt),
        .dir(dir),
        .arith(arith),
        .y(y)
    );
    
    initial clk = 1'b0;
    always #5 clk = ~clk;
    
    function automatic logic [31:0] barrel_expected (
        input logic [31:0] xa, 
        input logic [4:0] xshamt, 
        input logic xdir, xarith
        );
            unique case ({xdir,xarith})
                2'b00: barrel_expected = xa << xshamt;
                2'b10: barrel_expected = xa >> xshamt;
                2'b11: barrel_expected = $signed(xa) >>> xshamt;
                default: barrel_expected = xa << xshamt;
            endcase
    endfunction
    
    initial begin
        repeat (100000) begin
            a     = $urandom;
            shamt = $urandom_range(31,0);
            dir   = $urandom;
            arith = $urandom;

            #1;
            tests++;

            if (y !== barrel_expected(a, shamt, dir, arith)) begin
                errors++;
                $error("Mismatch: a=%h shamt=%0d dir=%b arith=%b expected=%h got=%h",
                       a, shamt, dir, arith,
                       barrel_expected(a, shamt, dir, arith),
                       y);
            end
        end

        $display("Tests: %0d  Errors: %0d", tests, errors);
        $stop;
    end
endmodule
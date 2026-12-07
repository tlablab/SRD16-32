module forwarding_unit_tb;
 
    logic [3:0]  rs1_ex, rs2_ex, rd_mem, rd_wb;
    logic        reg_write_mem, reg_write_wb;
    logic [1:0]  forward_a, forward_b;
    logic [1:0]  exp_a, exp_b;
 
    int errors = 0;
    int checks = 0;
 
    forwarding_unit dut (
        .rs1_ex        (rs1_ex),
        .rs2_ex        (rs2_ex),
        .rd_mem        (rd_mem),
        .rd_wb         (rd_wb),
        .reg_write_mem (reg_write_mem),
        .reg_write_wb  (reg_write_wb),
        .forward_a     (forward_a),
        .forward_b     (forward_b)
    );
 
    // reference: EX/MEM first, then MEM/WB, else reg file; ignore r0
    function automatic logic [1:0] expect_fwd(input logic [3:0] rs);
        if (reg_write_mem && (rd_mem != 4'd0) && (rd_mem == rs))
            return 2'b01;
        else if (reg_write_wb && (rd_wb != 4'd0) && (rd_wb == rs))
            return 2'b10;
        else
            return 2'b00;
    endfunction
 
    initial begin
        $display("forwarding_unit_tb: exhaustive sweep");
 
        for (int wm = 0; wm < 2;  wm++)
        for (int ww = 0; ww < 2;  ww++)
        for (int rm = 0; rm < 16; rm++)
        for (int rw = 0; rw < 16; rw++)
        for (int a  = 0; a  < 16; a++)
        for (int b  = 0; b  < 16; b++) begin
            reg_write_mem = wm[0];
            reg_write_wb  = ww[0];
            rd_mem        = rm[3:0];
            rd_wb         = rw[3:0];
            rs1_ex        = a[3:0];
            rs2_ex        = b[3:0];
            #1;
            exp_a = expect_fwd(rs1_ex);
            exp_b = expect_fwd(rs2_ex);
            checks++;
            if (forward_a !== exp_a || forward_b !== exp_b) begin
                errors++;
                $display("  MISMATCH wm=%0b ww=%0b rd_mem=%0d rd_wb=%0d rs1=%0d rs2=%0d : fa=%0b/%0b fb=%0b/%0b",
                         reg_write_mem, reg_write_wb, rd_mem, rd_wb, rs1_ex, rs2_ex,
                         forward_a, exp_a, forward_b, exp_b);
            end
        end
 
        $display("forwarding_unit_tb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("forwarding_unit_tb: PASS");
        else             $display("forwarding_unit_tb: FAIL");
        $stop;
    end
 
endmodule
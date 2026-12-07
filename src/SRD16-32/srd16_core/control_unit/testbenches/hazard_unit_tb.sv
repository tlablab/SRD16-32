module hazard_unit_tb;
 
    logic [3:0] rs1_id, rs2_id, rd_ex;
    logic       mem_read_ex;
    logic       load_use;
    logic       expected;
 
    int errors = 0;
    int checks = 0;
 
    hazard_unit dut (
        .rs1_id      (rs1_id),
        .rs2_id      (rs2_id),
        .rd_ex       (rd_ex),
        .mem_read_ex (mem_read_ex),
        .load_use    (load_use)
    );
 
    initial begin
        $display("hazard_unit_tb: exhaustive sweep");
 
        for (int mr = 0; mr < 2;  mr++)
        for (int re = 0; re < 16; re++)
        for (int a  = 0; a  < 16; a++)
        for (int b  = 0; b  < 16; b++) begin
            mem_read_ex = mr[0];
            rd_ex       = re[3:0];
            rs1_id      = a[3:0];
            rs2_id      = b[3:0];
            #1;
            expected = mem_read_ex && (rd_ex != 4'd0) &&
                       ((rd_ex == rs1_id) || (rd_ex == rs2_id));
            checks++;
            if (load_use !== expected) begin
                errors++;
                $display("  MISMATCH mr=%0b rd_ex=%0d rs1=%0d rs2=%0d : load_use=%0b exp=%0b",
                         mem_read_ex, rd_ex, rs1_id, rs2_id, load_use, expected);
            end
        end
 
        $display("hazard_unit_tb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("hazard_unit_tb: PASS");
        else             $display("hazard_unit_tb: FAIL");
        $stop;
    end
 
endmodule
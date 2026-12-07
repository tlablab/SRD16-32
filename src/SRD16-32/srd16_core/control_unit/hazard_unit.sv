module hazard_unit (
    input  wire [3:0] rs1_id,
    input  wire [3:0] rs2_id,
    input  wire [3:0] rd_ex,
    input  wire       mem_read_ex,
    output logic      load_use 
);
 
    always_comb begin
        load_use = mem_read_ex
                && (rd_ex != 4'd0)
                && ((rd_ex == rs1_id) || (rd_ex == rs2_id));
    end
 
endmodule
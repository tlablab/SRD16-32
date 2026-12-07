module pc_next_mux (
    input logic [1:0] pc_sel,
    input logic [31:0] pc_plus4,
    input logic [31:0] branch_target,
    input logic [31:0] jalr_target,
    input logic [31:0] system_target,
    output logic [31:0] pc_next
);

    always_comb begin
        unique case (pc_sel)
            2'b00: pc_next = pc_plus4;
            2'b01: pc_next = branch_target;
            2'b10: pc_next = jalr_target;
            2'b11: pc_next = system_target;
        endcase
    end

endmodule
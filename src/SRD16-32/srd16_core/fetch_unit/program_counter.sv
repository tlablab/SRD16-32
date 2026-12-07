module program_counter (
    input logic clk,
    input logic rst_n,
    input logic stall,
    input logic [31:0] pc_next,
    output logic [31:0] pc
);
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 32'b0;
        end else begin
            if(!stall) pc <= pc_next;
        end
    end

endmodule
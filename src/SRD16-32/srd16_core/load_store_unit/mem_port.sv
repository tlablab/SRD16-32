module mem_port (
    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [1:0]  mem_size,
    output logic [31:0] dmem_addr,
    output logic [31:0] dmem_wdata,
    output logic        dmem_we,
    output logic [3:0]  dmem_be,
    output logic        dmem_req,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_ready,
    output logic [31:0] load_data
);
    assign dmem_addr  = addr;
    assign dmem_we    = mem_write;
    assign dmem_req   = mem_read | mem_write;
    assign load_data  = dmem_rdata;

    always_comb begin
        unique case (mem_size)
            2'b01: begin 
                dmem_wdata = {4{wdata[7:0]}};
                dmem_be    = 4'b0001 << addr[1:0];
            end
            2'b10: begin 
                dmem_wdata = {2{wdata[15:0]}};
                dmem_be    = addr[1] ? 4'b1100 : 4'b0011;
            end
            default: begin 
                dmem_wdata = wdata;
                dmem_be    = 4'b1111;
            end
        endcase
    end
endmodule
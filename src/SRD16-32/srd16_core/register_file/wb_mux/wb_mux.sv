module wb_mux (
    input  logic [2:0]  wb_src,
    input  logic [31:0] alu_res,
    input  logic [31:0] pc_plus4,

    input  logic [31:0] dmem_rdata,
    input  logic [1:0]  addr_lo,       // wb_alu_res[1:0]
    input  logic [1:0]  mem_size,      // 00 word, 01 byte, 10 halfword
    input  logic        mem_unsigned,

    output logic [31:0] load_val_o,
    output logic [31:0] wdata
);

    logic [31:0] load_val;
    logic [7:0]  byte_sel;
    logic [15:0] half_sel;
    logic        sign_b, sign_h;
    
    assign load_val_o = load_val;

    always_comb begin
        unique case (addr_lo)
            2'd0: byte_sel = dmem_rdata[ 7: 0];
            2'd1: byte_sel = dmem_rdata[15: 8];
            2'd2: byte_sel = dmem_rdata[23:16];
            2'd3: byte_sel = dmem_rdata[31:24];
        endcase
    end
    assign half_sel = addr_lo[1] ? dmem_rdata[31:16] : dmem_rdata[15:0];

    always_comb begin
        unique case (addr_lo)
            2'd0: sign_b = dmem_rdata[7];
            2'd1: sign_b = dmem_rdata[15];
            2'd2: sign_b = dmem_rdata[23];
            2'd3: sign_b = dmem_rdata[31];
        endcase
    end
    assign sign_h = addr_lo[1] ? dmem_rdata[31] : dmem_rdata[15];

    logic ext_b, ext_h;
    assign ext_b = sign_b & ~mem_unsigned;
    assign ext_h = sign_h & ~mem_unsigned;

    always_comb begin
        unique case (mem_size)
            2'b01:   load_val = {{24{ext_b}}, byte_sel};
            2'b10:   load_val = {{16{ext_h}}, half_sel};
            default: load_val = dmem_rdata; 
        endcase
    end

    assign wdata = ({32{wb_src[0]}} & alu_res)
                 | ({32{wb_src[1]}} & load_val)
                 | ({32{wb_src[2]}} & pc_plus4);

endmodule
module gpu_mmio #(
    parameter int CMD_WORDS = 256
)(
    input  logic        clk,
    input  logic        rst_n,

    input  logic        sel,
    input  logic [31:0] addr, 
    input  logic [31:0] wdata,
    input  logic        we,
    input  logic        req,
    output logic [31:0] rdata,
    output logic        ready,

    output logic        gpu_run, 
    output logic        gpu_clr,
    output logic        gpu_target,
    input  logic        gpu_idle,
    input  logic        gpu_clr_busy,
    input  logic        gpu_unsupported,
    input  logic        gpu_frame_tick,

    input  logic [15:0] cmd_addr,
    input  logic        cmd_re,
    output logic [31:0] cmd_data
);
    localparam int CAW = $clog2(CMD_WORDS);

    wire is_cmdram = addr[12];
    wire is_regs   = ~addr[12];

    wire reg_write = sel & req & we & is_regs;
    wire ram_write = sel & req & we & is_cmdram;

    logic [31:0] cmem [0:CMD_WORDS-1];

    wire [CAW-1:0] cpu_a = addr[CAW+1:2];
    wire [CAW-1:0] gpu_a = cmd_addr[CAW-1:0];

    always_ff @(posedge clk) begin
        if (ram_write) cmem[cpu_a] <= wdata;
        if (cmd_re)    cmd_data    <= cmem[gpu_a];
    end

    localparam logic [3:0] R_CTRL   = 4'h0;
    localparam logic [3:0] R_STATUS = 4'h1;
    localparam logic [3:0] R_FRAMES = 4'h2;
    localparam logic [3:0] R_TARGET = 4'h3;

    wire [1:0] reg_sel = addr[3:2];
    wire       reg_hit = is_regs;

    logic [31:0] frames;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            gpu_run    <= 1'b0;
            gpu_clr    <= 1'b0;
            gpu_target <= 1'b0;
            frames  <= '0;
        end else begin
            gpu_run <= 1'b0;
            gpu_clr <= 1'b0;

            if (reg_write && reg_hit && (reg_sel == R_TARGET[1:0]))
                gpu_target <= wdata[0];

            if (reg_write && reg_hit && (reg_sel == R_CTRL[1:0])) begin
                gpu_run <= wdata[0];
                gpu_clr <= wdata[1];
            end

            if (gpu_frame_tick) frames <= frames + 1'b1;
        end
    end

    always_comb begin
        rdata = 32'h0;
        if (reg_hit) begin
            case (reg_sel)
                R_STATUS[1:0]: rdata = {29'h0, gpu_unsupported, gpu_clr_busy, gpu_idle};
                R_FRAMES[1:0]: rdata = frames;
                R_TARGET[1:0]: rdata = {31'h0, gpu_target};
                default:       rdata = 32'h0;
            endcase
        end
    end

    assign ready = 1'b1;

endmodule
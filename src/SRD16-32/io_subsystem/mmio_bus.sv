module mmio_bus (
    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic        we,
    input  logic        req,
    output logic [31:0] rdata,
    output logic        ready,
    output logic        sel_gpio,
    output logic        sel_intc,
    output logic        sel_timer0,
    output logic        sel_timer1,
    output logic        sel_uart,
    output logic        sel_gpu,
    input  logic [31:0] gpio_rdata,
    input  logic [31:0] intc_rdata,
    input  logic [31:0] timer0_rdata,
    input  logic [31:0] timer1_rdata,
    input  logic [31:0] uart_rdata,
    input  logic [31:0] gpu_rdata
);
    wire cmdram = addr[12];
    wire [2:0] periph = addr[8:6];

    assign sel_gpio   = ~cmdram & (periph == 3'b000);
    assign sel_intc   = ~cmdram & (periph == 3'b001);
    assign sel_timer0 = ~cmdram & (periph == 3'b010);
    assign sel_timer1 = ~cmdram & (periph == 3'b011);
    assign sel_uart   = ~cmdram & (periph == 3'b100);
    assign sel_gpu    =  cmdram | (periph == 3'b101);

    always_comb begin
        if (cmdram) begin
            rdata = gpu_rdata;
        end else begin
            unique case (periph)
                3'b000:  rdata = gpio_rdata;
                3'b001:  rdata = intc_rdata;
                3'b010:  rdata = timer0_rdata;
                3'b011:  rdata = timer1_rdata;
                3'b100:  rdata = uart_rdata;
                default: rdata = gpu_rdata;
            endcase
        end
    end

    assign ready = 1'b1;

endmodule
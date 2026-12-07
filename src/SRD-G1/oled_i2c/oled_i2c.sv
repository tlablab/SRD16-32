module oled_i2c
    import gpu_pkg::*;
#(
    parameter int         CLK_HZ = 27_000_000,
    parameter int         I2C_HZ = 400_000,
    parameter logic [6:0] I2C_ADDR = 7'h3C
)(
    input  logic          clk,
    input  logic          rst_n,
 
    output logic [XW-1:0] rx,
    output logic [YW-1:0] ry,
    input  logic          rpix,
 
    inout  wire           scl,
    inout  wire           sda,
 
    output logic          frame_tick,
    output logic          nack
);
    localparam int PAGES   = FB_H / 8;
    localparam int DIV     = CLK_HZ / (I2C_HZ * 4);
    localparam int NINIT   = 26;
 
    logic scl_lo, sda_lo;
    assign scl = scl_lo ? 1'b0 : 1'bz;
    assign sda = sda_lo ? 1'b0 : 1'bz;
    wire  sda_in = sda;
 
    logic [$clog2(DIV+1)-1:0] divcnt;
    logic tick;
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            divcnt <= '0;
            tick   <= 1'b0;
        end else if (divcnt == DIV[$clog2(DIV+1)-1:0]) begin
            divcnt <= '0;
            tick   <= 1'b1;
        end else begin
            divcnt <= divcnt + 1'b1;
            tick   <= 1'b0;
        end
    end
 
    typedef enum logic [2:0] { B_IDLE, B_START, B_DATA, B_ACK, B_STOP } bstate_e;
    bstate_e bstate;
 
    logic [1:0] phase;
    logic [2:0] bitn;
    logic [7:0] shifter;
 
    logic       req_start, req_byte, req_stop;
    logic [7:0] req_data;
    logic       bus_done;
 
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            bstate   <= B_IDLE;
            phase    <= 2'd0;
            bitn     <= 3'd0;
            scl_lo   <= 1'b0;
            sda_lo   <= 1'b0;
            bus_done <= 1'b0;
            nack     <= 1'b0;
        end else begin
            bus_done <= 1'b0;
            case (bstate)
                B_IDLE: begin
                    if (req_start) begin
                        bstate <= B_START; phase <= 2'd0;
                    end else if (req_byte) begin
                        shifter <= req_data;
                        bitn    <= 3'd7;
                        bstate  <= B_DATA; phase <= 2'd0;
                    end else if (req_stop) begin
                        bstate <= B_STOP;  phase <= 2'd0;
                    end
                end
 
                B_START: if (tick) begin
                    phase <= phase + 2'd1;
                    case (phase)
                        2'd0: begin sda_lo <= 1'b0; scl_lo <= 1'b0; end
                        2'd1: sda_lo <= 1'b1;
                        2'd2: scl_lo <= 1'b1;
                        2'd3: begin bstate <= B_IDLE; bus_done <= 1'b1; end
                    endcase
                end
 
                B_DATA: if (tick) begin
                    phase <= phase + 2'd1;
                    case (phase)
                        2'd0: begin scl_lo <= 1'b1; sda_lo <= ~shifter[7]; end
                        2'd1: scl_lo <= 1'b0;
                        2'd2: ;
                        2'd3: begin
                            scl_lo  <= 1'b1;
                            shifter <= {shifter[6:0], 1'b0};
                            if (bitn == 3'd0) bstate <= B_ACK;
                            else              bitn   <= bitn - 3'd1;
                        end
                    endcase
                end
 
                B_ACK: if (tick) begin
                    phase <= phase + 2'd1;
                    case (phase)
                        2'd0: begin scl_lo <= 1'b1; sda_lo <= 1'b0; end
                        2'd1: scl_lo <= 1'b0;
                        2'd2: if (sda_in) nack <= 1'b1;
                        2'd3: begin
                            scl_lo   <= 1'b1;
                            bstate   <= B_IDLE;
                            bus_done <= 1'b1;
                        end
                    endcase
                end
 
                B_STOP: if (tick) begin
                    phase <= phase + 2'd1;
                    case (phase)
                        2'd0: begin sda_lo <= 1'b1; scl_lo <= 1'b1; end
                        2'd1: scl_lo <= 1'b0;
                        2'd2: sda_lo <= 1'b0;
                        2'd3: begin bstate <= B_IDLE; bus_done <= 1'b1; end
                    endcase
                end
 
                default: bstate <= B_IDLE;
            endcase
        end
    end
 
    function automatic logic [7:0] init_rom(input int i);
        case (i)
            0:  init_rom = 8'hAE;             // display off
            1:  init_rom = 8'hD5;             // clock divide
            2:  init_rom = 8'h80;
            3:  init_rom = 8'hA8;             // multiplex ratio
            4:  init_rom = 8'h3F;             //   = FB_H-1
            5:  init_rom = 8'hD3;             // display offset
            6:  init_rom = 8'h00;
            7:  init_rom = 8'h40;             // start line 0
            8:  init_rom = 8'h8D;             // charge pump
            9:  init_rom = 8'h14;             //   enable
            10: init_rom = 8'h20;             // memory addressing mode
            11: init_rom = 8'h00;             //   horizontal
            12: init_rom = 8'hA1;             // segment remap
            13: init_rom = 8'hC8;             // COM scan direction
            14: init_rom = 8'hDA;             // COM pins
            15: init_rom = 8'h12;
            16: init_rom = 8'h81;             // contrast
            17: init_rom = 8'hCF;
            18: init_rom = 8'hD9;             // pre-charge
            19: init_rom = 8'hF1;
            20: init_rom = 8'hDB;             // VCOMH
            21: init_rom = 8'h40;
            22: init_rom = 8'hA4;             // resume from RAM
            23: init_rom = 8'hA6;             // normal (not inverted)
            24: init_rom = 8'h2E;             // scroll off
            25: init_rom = 8'hAF;             // display on
            default: init_rom = 8'hE3;        // NOP
        endcase
    endfunction
 
    function automatic logic [7:0] win_rom(input int i);
        case (i)
            0: win_rom = 8'h21;
            1: win_rom = 8'h00;
            2: win_rom = 8'(FB_W-1);
            3: win_rom = 8'h22;
            4: win_rom = 8'h00;
            5: win_rom = 8'(PAGES-1);
            default: win_rom = 8'hE3;
        endcase
    endfunction
 
    typedef enum logic [4:0] {
        F_RST, F_I_START, F_I_ADDR, F_I_CTRL, F_I_BYTE, F_I_STOP,
        F_W_START, F_W_ADDR, F_W_CTRL, F_W_BYTE, F_W_STOP,
        F_D_START, F_D_ADDR, F_D_CTRL, F_D_FETCH, F_D_BYTE, F_D_STOP, F_D_END
    } fstate_e;
    fstate_e fstate;
 
    logic [5:0]  icnt;
    logic [2:0]  page;
    logic [6:0]  col;
    logic [2:0]  fetch_n;
    logic [7:0]  databyte;
    logic [1:0]  fetch_dly;
 
    wire [7:0] addr_w = {I2C_ADDR, 1'b0};
 
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            fstate     <= F_RST;
            icnt       <= '0;
            page       <= '0;
            col        <= '0;
            fetch_n    <= '0;
            fetch_dly  <= '0;
            databyte   <= '0;
            req_start  <= 1'b0;
            req_byte   <= 1'b0;
            req_stop   <= 1'b0;
            frame_tick <= 1'b0;
            rx         <= '0;
            ry         <= '0;
        end else begin
            req_start  <= 1'b0;
            req_byte   <= 1'b0;
            req_stop   <= 1'b0;
            frame_tick <= 1'b0;
 
            case (fstate)
                F_RST: begin icnt <= '0; fstate <= F_I_START; end
 
                F_I_START: begin req_start <= 1'b1; fstate <= F_I_ADDR; end
                F_I_ADDR:  if (bus_done) begin
                    req_byte <= 1'b1; req_data <= addr_w; fstate <= F_I_CTRL;
                end
                F_I_CTRL:  if (bus_done) begin
                    req_byte <= 1'b1; req_data <= 8'h00; fstate <= F_I_BYTE;
                end
                F_I_BYTE:  if (bus_done) begin
                    if (icnt == 6'(NINIT)) begin
                        req_stop <= 1'b1; fstate <= F_I_STOP;
                    end else begin
                        req_byte <= 1'b1; req_data <= init_rom(int'(icnt));
                        icnt     <= icnt + 1'b1;
                    end
                end
                F_I_STOP:  if (bus_done) begin
                    icnt <= '0; page <= '0; col <= '0; fstate <= F_W_START;
                end
 
                F_W_START: begin req_start <= 1'b1; fstate <= F_W_ADDR; end
                F_W_ADDR:  if (bus_done) begin
                    req_byte <= 1'b1; req_data <= addr_w; fstate <= F_W_CTRL;
                end
                F_W_CTRL:  if (bus_done) begin
                    req_byte <= 1'b1; req_data <= 8'h00; fstate <= F_W_BYTE;
                end
                F_W_BYTE:  if (bus_done) begin
                    if (icnt == 6'd6) begin
                        req_stop <= 1'b1; fstate <= F_W_STOP;
                    end else begin
                        req_byte <= 1'b1; req_data <= win_rom(int'(icnt));
                        icnt     <= icnt + 1'b1;
                    end
                end
                F_W_STOP:  if (bus_done) begin
                    icnt <= '0; fstate <= F_D_START;
                end
 
                F_D_START: begin req_start <= 1'b1; fstate <= F_D_ADDR; end
                F_D_ADDR:  if (bus_done) begin
                    req_byte <= 1'b1; req_data <= addr_w; fstate <= F_D_CTRL;
                end
                F_D_CTRL:  if (bus_done) begin
                    req_byte  <= 1'b1; req_data <= 8'h40;
                    fetch_n   <= '0; fetch_dly <= '0;
                    fstate    <= F_D_FETCH;
                end
 
                F_D_FETCH: begin
                    rx <= XW'(col);
                    ry <= YW'({page, fetch_n});
                    fetch_dly <= fetch_dly + 2'd1;
                    if (fetch_dly == 2'd2) begin
                        databyte  <= {rpix, databyte[7:1]};
                        fetch_dly <= '0;
                        if (fetch_n == 3'd7) fstate <= F_D_BYTE;
                        else                 fetch_n <= fetch_n + 3'd1;
                    end
                end
 
                F_D_BYTE: if (bus_done) begin
                    req_byte <= 1'b1; req_data <= databyte;
                    if (col == 7'(FB_W-1)) begin
                        col <= '0;
                        if (page == 3'(PAGES-1)) fstate <= F_D_STOP;
                        else begin
                            page    <= page + 3'd1;
                            fetch_n <= '0; fetch_dly <= '0;
                            fstate  <= F_D_FETCH;
                        end
                    end else begin
                        col     <= col + 7'd1;
                        fetch_n <= '0; fetch_dly <= '0;
                        fstate  <= F_D_FETCH;
                    end
                end
 
                F_D_STOP: if (bus_done) begin
                    req_stop <= 1'b1;
                    fstate   <= F_D_END;
                end
 
                F_D_END: if (bus_done) begin
                    frame_tick <= 1'b1;
                    icnt       <= '0;
                    page       <= '0;
                    col        <= '0;
                    fstate     <= F_W_START;
                end
 
                default: fstate <= F_RST;
            endcase
        end
    end
 
endmodule
module srd16_top_debug #(
    parameter int DEBUG_MODE = 1
)(
    input  logic       clk_in,     // 27 MHz, pin 52
    input  logic       rst_n_in,   // button
    output logic [5:0] led
);
    logic [31:0] counter;
 
    // Free-running off the RAW input clock -- deliberately independent of the
    // PLL and of any reset, so it blinks even if both are broken.
    always_ff @(posedge clk_in) begin
        counter <= counter + 1'b1;
    end
 
    // ~1.6 Hz at 27 MHz
    localparam int TICK = 24;
 
    if (DEBUG_MODE == 0) begin : g_blink
 
        // Stage 1: pure counter on the LEDs (active low).
        assign led = ~counter[TICK+5 : TICK];
 
    end else begin : g_reset_probe
 
        // Stage 2: watch the reset chain.
        logic clk, rst_n, locked;
 
        clk_rst_unit u_clkrst (
            .clk_in   (clk_in),
            .rst_n_in (rst_n_in),
            .clk      (clk),
            .rst_n    (rst_n),
            .locked   (locked)
        );
 
        assign led[0] = ~locked;          // lit  = PLL locked
        assign led[1] = ~rst_n;           // lit  = reset released
        assign led[2] = ~rst_n_in;        // lit  = reset button not pressed
        assign led[3] = 1'b1;             // off
        assign led[4] = 1'b1;             // off
        assign led[5] = ~counter[TICK];   // heartbeat: proves clk_in is alive
 
    end
 
endmodule
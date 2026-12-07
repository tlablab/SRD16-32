module adder_subtractor #(
    parameter int USE_DSP = 0
)(
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic        sub,
    output logic [31:0] sum,
    output logic        cout
);

    if (USE_DSP == 0) begin : g_fabric
        logic [32:0] result;
        assign result = {1'b0, a} + {1'b0, (b ^ {32{sub}})} + 33'(sub);
        assign sum    = result[31:0];
        assign cout   = result[32];

    end else begin : g_dsp
        logic [32:0] dsp_a, dsp_b;
        logic [33:0] dsp_out;

        assign dsp_a = {a,                 sub};
        assign dsp_b = {(b ^ {32{sub}}),   sub};
        
        Gowin_ALU54 u_dsp(
            .dout(dsp_out),
            .caso(),
            .a(dsp_a),
            .b(dsp_b)
        );

        assign sum  = dsp_out[32:1];
        assign cout = dsp_out[33];

    end

endmodule
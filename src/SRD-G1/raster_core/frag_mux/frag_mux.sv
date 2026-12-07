module frag_mux
    import gpu_pkg::*;
(
    input  fragment_t in0,
    input  logic      in0_valid,
    output logic      in0_ready,

    input  fragment_t in1,
    input  logic      in1_valid,
    output logic      in1_ready,

    output fragment_t out,
    output logic      out_valid,
    input  logic      out_ready
);
    assign out       = in0_valid ? in0 : in1;
    assign out_valid = in0_valid | in1_valid;

    assign in0_ready = out_ready;
    assign in1_ready = out_ready & ~in0_valid;

endmodule
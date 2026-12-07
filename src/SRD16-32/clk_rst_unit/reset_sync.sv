module reset_sync (
    input  logic clk,
    input  logic rst_n_async,
    output logic rst_n_sync
);
    logic s1, s2;

    always_ff @(posedge clk or negedge rst_n_async) begin
        if (!rst_n_async) begin
            s1 <= 1'b0;
            s2 <= 1'b0;
        end else begin
            s1 <= 1'b1;
            s2 <= s1;
        end
    end

    assign rst_n_sync = s2;
endmodule
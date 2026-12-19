// __NAME__: replace with your design
module __NAME__ #(
    parameter int W = 8
) (
    input  logic         clk,
    input  logic         rst,
    input  logic [W-1:0] a,
    input  logic [W-1:0] b,
    output logic [W:0]   sum
);
    always_ff @(posedge clk) begin
        if (rst) sum <= '0;
        else     sum <= a + b;
    end
endmodule

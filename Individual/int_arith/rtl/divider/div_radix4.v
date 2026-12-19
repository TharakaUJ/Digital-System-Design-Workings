//============================================================================
// div_radix4.v : HIGH-PERFORMANCE divider (radix-4, UNSIGNED)
//   2 quotient bits / clock: sh is compared with D, 2D, 3D in parallel
//   (three subtractors) and the largest multiple that fits is selected.
//   Latency = w/2 + 1 cycles (half of the restoring divider).
//============================================================================
module div_radix4 (
    input              clk,
    input              rst_n,
    input              start,
    input      [7:0]   w,
    input      [127:0] n,
    input      [127:0] d,
    output reg         busy,
    output reg         done,
    output     [127:0] q,
    output     [127:0] r
);
    reg [127:0] R, Q, D;
    reg [129:0] D3;
    reg [7:0]   cnt;

    wire [129:0] sh = {R, Q[127:126]};
    wire [130:0] x1 = {1'b0, sh} - {3'b0, D};
    wire [130:0] x2 = {1'b0, sh} - {2'b0, D, 1'b0};
    wire [130:0] x3 = {1'b0, sh} - {1'b0, D3};
    wire ge1 = ~x1[130], ge2 = ~x2[130], ge3 = ~x3[130];

    wire [1:0]   dig = ge3 ? 2'd3 : ge2 ? 2'd2 : ge1 ? 2'd1 : 2'd0;
    wire [127:0] rn  = ge3 ? x3[127:0] : ge2 ? x2[127:0] :
                       ge1 ? x1[127:0] : sh[127:0];

    assign q = Q;
    assign r = R;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 0; done <= 0; R <= 0; Q <= 0; D <= 0; D3 <= 0; cnt <= 0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                R <= 0; Q <= n << (8'd128 - w); D <= d;
                D3 <= {2'b0, d} + {1'b0, d, 1'b0};
                cnt <= w >> 1; busy <= 1'b1;
            end else if (busy) begin
                R   <= rn;
                Q   <= {Q[125:0], dig};
                cnt <= cnt - 1'b1;
                if (cnt == 8'd1) begin busy <= 1'b0; done <= 1'b1; end
            end
        end
    end
endmodule

//============================================================================
// div_restoring.v : LOW-COST divider (radix-2 restoring, UNSIGNED)
//   1 quotient bit / clock, one subtractor.  Latency = w + 1 cycles.
//   {R,Q} shift register trick: dividend bits leave Q as quotient bits enter.
//   Division by zero: q = all ones, r = dividend (falls out naturally).
//============================================================================
module div_restoring (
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
    reg [7:0]   cnt;

    wire [128:0] sh   = {R, Q[127]};
    wire [129:0] diff = {1'b0, sh} - {2'b0, D};
    wire         ge   = ~diff[129];

    assign q = Q;
    assign r = R;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 0; done <= 0; R <= 0; Q <= 0; D <= 0; cnt <= 0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                R <= 0; Q <= n << (8'd128 - w); D <= d; cnt <= w; busy <= 1'b1;
            end else if (busy) begin
                R   <= ge ? diff[127:0] : sh[127:0];
                Q   <= {Q[126:0], ge};
                cnt <= cnt - 1'b1;
                if (cnt == 8'd1) begin busy <= 1'b0; done <= 1'b1; end
            end
        end
    end
endmodule

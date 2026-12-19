//============================================================================
// ksa.v : Kogge-Stone parallel-prefix adder (W bits, no carry-in/out)
// log2(W) prefix levels -> minimum depth, at the price of O(W log W) cells.
// (Written as an unrolled loop: every level halves nothing, it doubles the
//  prefix span: 1,2,4,...)
//============================================================================
module ksa #(parameter W = 32) (
    input  [W-1:0] a,
    input  [W-1:0] b,
    output [W-1:0] sum
);
    function integer clog2;
        input integer v;
        integer t;
        begin
            t = v - 1; clog2 = 0;
            while (t > 0) begin clog2 = clog2 + 1; t = t >> 1; end
        end
    endfunction
    localparam L = clog2(W);

    reg [W-1:0] g, p, gn, pn, p0, s;
    integer l, i;
    always @* begin
        g = a & b;  p = a ^ b;  p0 = p;
        for (l = 0; l < L; l = l + 1) begin
            gn = g; pn = p;
            for (i = (1 << l); i < W; i = i + 1) begin
                gn[i] = g[i] | (p[i] & g[i - (1 << l)]);
                pn[i] = p[i] & p[i - (1 << l)];
            end
            g = gn; p = pn;
        end
        s = p0 ^ {g[W-2:0], 1'b0};
    end
    assign sum = s;
endmodule

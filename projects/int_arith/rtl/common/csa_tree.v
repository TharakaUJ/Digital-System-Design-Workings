//============================================================================
// csa_tree.v : Wallace-style carry-save reduction of N operands (W bits each)
// down to two vectors (s, c) with  sum(ops) == s + c  (mod 2^W).
// Built recursively: each level groups operands in threes using 3:2 counters
// (full adders), so depth is ~ log_{1.5}(N).
//============================================================================
module csa_tree #(parameter N = 4, parameter W = 8) (
    input  [N*W-1:0] ops,
    output [W-1:0]   s,
    output [W-1:0]   c
);
    generate
        if (N == 1) begin : n1
            assign s = ops[W-1:0];
            assign c = {W{1'b0}};
        end else if (N == 2) begin : n2
            assign s = ops[W-1:0];
            assign c = ops[2*W-1:W];
        end else begin : red
            localparam G = N / 3;
            localparam R = N % 3;
            localparam M = 2*G + R;
            reg  [M*W-1:0] nxt;
            reg  [W-1:0]   x, y, z, maj;
            integer g;
            always @* begin
                nxt = {M*W{1'b0}};
                for (g = 0; g < G; g = g + 1) begin          // 3:2 counters
                    x = ops[(3*g+0)*W +: W];
                    y = ops[(3*g+1)*W +: W];
                    z = ops[(3*g+2)*W +: W];
                    maj = (x & y) | (x & z) | (y & z);
                    nxt[(2*g)*W   +: W] = x ^ y ^ z;           // sum
                    nxt[(2*g+1)*W +: W] = {maj[W-2:0], 1'b0};  // carry (<<1)
                end
                for (g = 0; g < R; g = g + 1)                // pass-through
                    nxt[(2*G+g)*W +: W] = ops[(3*G+g)*W +: W];
            end
            csa_tree #(.N(M), .W(W)) nx (.ops(nxt), .s(s), .c(c));
        end
    endgenerate
endmodule

//============================================================================
// mul_booth_csa.v : HIGH-PERFORMANCE multiplier (combinational core)
//   radix-4 Booth recoding  -> ~W/2 partial products
//   Wallace/CSA tree        -> O(log N) reduction
//   Kogge-Stone final adder -> O(log W) carry propagation
// Handles signed or unsigned operands (sgn=1 -> two's complement).
// p = low 2W bits of the (signed/unsigned) product.
//============================================================================
module mul_booth_csa #(parameter W = 32) (   // W must be even
    input  [W-1:0]   a,
    input  [W-1:0]   b,
    input            sgn,
    output [2*W-1:0] p
);
    localparam NB = (W + 2) / 2;      // number of Booth digits
    localparam PW = 2*W + 2;          // internal accumulation width

    wire [W:0]   a_x   = {sgn & a[W-1], a};            // W+1 bit signed
    wire [W+1:0] b_x   = {{2{sgn & b[W-1]}}, b};       // W+2 bit signed
    wire [W+2:0] b_pad = {b_x, 1'b0};

    // partial products (+ one row holding the "+1" of every negated product)
    reg [(NB+1)*PW-1:0] ops;
    reg [2:0]    bits;
    reg          one, two, neg;
    reg [W+1:0]  mag, sel;
    reg [PW-1:0] full, negrow;
    integer i;
    always @* begin
        negrow = {PW{1'b0}};
        for (i = 0; i < NB; i = i + 1) begin
            bits = b_pad[2*i +: 3];
            one  = bits[1] ^ bits[0];                        // 001,010,101,110
            two  = (bits == 3'b011) | (bits == 3'b100);      // +-2A
            neg  = bits[2] & ~(bits[1] & bits[0]);           // 100,101,110
            mag  = ({(W+2){one}} & {a_x[W], a_x}) |
                   ({(W+2){two}} & {a_x, 1'b0});
            sel  = mag ^ {(W+2){neg}};                       // 1's complement
            full = {{(PW-W-2){sel[W+1]}}, sel};              // sign extend
            ops[i*PW +: PW] = full << (2*i);
            negrow[2*i] = neg;                               // the "+1"
        end
        ops[NB*PW +: PW] = negrow;
    end

    wire [PW-1:0] s, c, sum;
    csa_tree #(.N(NB+1), .W(PW)) tree (.ops(ops), .s(s), .c(c));
    ksa      #(.W(PW))           fin  (.a(s), .b(c), .sum(sum));

    assign p = sum[2*W-1:0];
endmodule

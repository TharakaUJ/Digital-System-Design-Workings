// Shared back end: denormalise, round, pack and raise the OF/UF/NX flags.
//
// The unrounded value is  m.g.st * 2^(e-127)  where m is 24 bits, g is the
// bit below it and st is the OR of everything below that. For mul/div and
// normal add/sub results m[23] = 1; e is the biased exponent of that bit and
// may be <= 0 (result is subnormal) or >= 255 (overflow).
//
// rm: 0 RNE, 1 RTZ, 2 RDN, 3 RUP. Tininess is detected after rounding.
module fp_round (
    input  logic        sign,
    input  logic signed [10:0] e,
    input  logic [23:0] m,
    input  logic        g,
    input  logic        st,
    input  logic [1:0]  rm,

    output logic [31:0] result,
    output logic        overflow,
    output logic        underflow,
    output logic        inexact
);
    localparam logic [1:0] RNE = 2'd0, RTZ = 2'd1, RDN = 2'd2, RUP = 2'd3;

    function automatic logic round_up(input logic [1:0] mode, input logic neg,
                                      input logic lsb, input logic gd, input logic sk);
        case (mode)
            RNE:     round_up = gd & (sk | lsb);
            RDN:     round_up = neg & (gd | sk);
            RUP:     round_up = ~neg & (gd | sk);
            default: round_up = 1'b0;
        endcase
    endfunction

    // Denormalise: shift right by 1-e so the exponent field becomes 0.
    wire        subnormal = (e < 11'sd1);
    wire [10:0] shamt     = 11'sd1 - e;
    wire [25:0] v_sh;

    fp_rshift #(.W(26)) u_shift (
        .x  ({m, g, st}),
        .sh (shamt > 11'd26 ? 9'd26 : shamt[8:0]),
        .y  (v_sh)
    );

    wire [23:0] mq = subnormal ? v_sh[25:2] : m;
    wire        gq = subnormal ? v_sh[1]    : g;
    wire        sq = subnormal ? v_sh[0]    : st;

    // Round, then add into the exponent field: the hidden bit (or a rounding
    // carry) bumps the exponent, so subnormal -> normal needs no special case.
    wire        inc     = round_up(rm, sign, mq[0], gq, sq);
    wire [24:0] rounded = {1'b0, mq} + 25'(inc);
    wire [8:0]  e_adj   = subnormal ? 9'd0 : 9'(e - 11'sd1);
    wire [31:0] packed_ = {e_adj, 23'b0} + {7'b0, rounded};

    wire ovf = packed_[31] | (packed_[30:23] == 8'hFF);

    wire to_inf = (rm == RNE) | ((rm == RDN) & sign) | ((rm == RUP) & ~sign);
    wire [30:0] ovf_mag = to_inf ? 31'h7F800000 : 31'h7F7FFFFF;

    assign result   = {sign, ovf ? ovf_mag : packed_[30:0]};
    assign overflow = ovf;
    assign inexact  = gq | sq | ovf;

    // Tiny after rounding: rounding the 24-bit value (unbounded exponent)
    // must still land below the smallest normal number.
    wire inc24      = round_up(rm, sign, m[0], g, st);
    wire tiny_carry = (e == 11'sd0) & (&m) & inc24;
    assign underflow = subnormal & ~tiny_carry & inexact;
endmodule

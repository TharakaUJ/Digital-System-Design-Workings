// Add/subtract datapath, three pipeline stages (done is high 3 cycles after
// start):
//   1. order the operands by magnitude, exponent difference
//   2. align the smaller one (guard/round/sticky = 3 extra bits), add or sub
//   3. normalise (carry or leading-zero shift)
// The result is left unrounded for fp_round. Subnormal inputs and results need
// no special path: exponent 1 / hidden bit 0, and the left shift stops at e=1.
module fp_addsub (
    input  logic        clk,
    input  logic        rst,
    input  logic        start,
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic        sub,
    input  logic [1:0]  rm,              // RDN decides the sign of an exact zero

    output logic        done,
    output logic        sign,
    output logic signed [10:0] e,
    output logic [23:0] m,
    output logic        g,
    output logic        st
);
    localparam logic [1:0] RDN = 2'd2;

    logic v1, v2, v3;
    always_ff @(posedge clk) begin
        if (rst) {v1, v2, v3} <= '0;
        else     {v1, v2, v3} <= {start, v1, v2};
    end
    assign done = v3;

    // ---- stage 1: swap so |x| >= |y|, exponent difference ------------------
    wire        ha = |a[30:23], hb = |b[30:23];
    wire [7:0]  ea = ha ? a[30:23] : 8'd1;
    wire [7:0]  eb = hb ? b[30:23] : 8'd1;
    wire        sb = b[31] ^ sub;
    wire        swap = b[30:0] > a[30:0];

    logic        s1_sign, s1_sub;
    logic [7:0]  s1_e, s1_d;
    logic [23:0] s1_mx, s1_my;

    always_ff @(posedge clk) begin
        s1_sign <= swap ? sb : a[31];
        s1_sub  <= a[31] ^ sb;
        s1_e    <= swap ? eb : ea;
        s1_d    <= swap ? eb - ea : ea - eb;
        s1_mx   <= swap ? {hb, b[22:0]} : {ha, a[22:0]};
        s1_my   <= swap ? {ha, a[22:0]} : {hb, b[22:0]};
    end

    // ---- stage 2: align and add/subtract ------------------------------------
    logic [26:0] my_aligned;
    fp_rshift #(.W(27)) u_align (.x({s1_my, 3'b000}), .sh({1'b0, s1_d}), .y(my_aligned));

    wire [27:0] mx_ext = {1'b0, s1_mx, 3'b000};
    wire [27:0] sum    = s1_sub ? mx_ext - {1'b0, my_aligned}
                                : mx_ext + {1'b0, my_aligned};

    logic        s2_sign, s2_sub;
    logic [7:0]  s2_e;
    logic [27:0] s2_sum;

    always_ff @(posedge clk) begin
        s2_sign <= s1_sign;
        s2_sub  <= s1_sub;
        s2_e    <= s1_e;
        s2_sum  <= sum;
    end

    // ---- stage 3: normalise -------------------------------------------------
    function automatic logic [4:0] lzc27(input logic [26:0] x);
        lzc27 = 5'd27;
        for (int i = 0; i < 27; i++)
            if (x[i]) lzc27 = 5'(26 - i);
    endfunction

    wire        carry   = s2_sum[27];
    wire        is_zero = ~(|s2_sum);
    wire [4:0]  lz      = lzc27(s2_sum[26:0]);
    wire [7:0]  sh_max  = s2_e - 8'd1;                    // keep exponent >= 1
    wire [4:0]  sh      = ({3'b0, lz} > sh_max) ? sh_max[4:0] : lz;
    wire [26:0] shifted = s2_sum[26:0] << sh;

    always_ff @(posedge clk) begin
        if (is_zero) begin
            sign <= s2_sub ? (rm == RDN) : s2_sign;
            e    <= 11'sd1;
        end else begin
            sign <= s2_sign;
            e    <= carry ? 11'(s2_e) + 11'sd1 : 11'(s2_e) - 11'(sh);
        end

        if (carry) begin
            m  <= s2_sum[27:4];
            g  <= s2_sum[3];
            st <= |s2_sum[2:0];
        end else begin
            m  <= shifted[26:3];
            g  <= shifted[2];
            st <= |shifted[1:0];
        end
    end
endmodule

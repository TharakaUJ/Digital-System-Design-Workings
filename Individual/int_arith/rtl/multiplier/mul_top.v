//============================================================================
// mul_top.v : run-time configurable 8/16/32/64/128-bit integer multiplier
//
//   width_sel : 0=8 1=16 2=32 3=64 4=128
//   is_signed : 1 = two's complement operands
//   product   : 256 bit result, already zero/sign extended
//
//   ARCH = 1 : Booth radix-4 + Wallace + Kogge-Stone   (performance, 2 cycles,
//              fully pipelined: a new multiply can start every clock)
//   ARCH = 0 : sequential shift-add                    (minimum logic, w+2 cycles)
//============================================================================
module mul_top #(parameter ARCH = 1) (
    input              clk,
    input              rst_n,
    input              start,
    input      [2:0]   width_sel,
    input              is_signed,
    input      [127:0] a,
    input      [127:0] b,
    output             busy,
    output             done,
    output     [255:0] product
);
    wire [7:0]   w;
    wire [127:0] ax, bx;
    width_decode wd (.sel(width_sel), .w(w));
    ext128 ea (.x(a), .sel(width_sel), .sgn(is_signed), .y(ax));
    ext128 eb (.x(b), .sel(width_sel), .sgn(is_signed), .y(bx));

    generate
    if (ARCH == 1) begin : g_fast
        reg [127:0] a_r, b_r;
        reg         s_r, v1, d_r;
        reg [255:0] p_r;
        wire [255:0] p_c;

        mul_booth_csa #(.W(128)) core (.a(a_r), .b(b_r), .sgn(s_r), .p(p_c));

        always @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                v1 <= 0; d_r <= 0; a_r <= 0; b_r <= 0; s_r <= 0; p_r <= 0;
            end else begin
                v1  <= start;
                d_r <= v1;
                if (start) begin a_r <= ax; b_r <= bx; s_r <= is_signed; end
                if (v1)    p_r <= p_c;
            end
        end
        assign busy    = v1;
        assign done    = d_r;
        assign product = p_r;
    end else begin : g_small
        // sign-magnitude wrapper around the unsigned sequential core
        wire na = is_signed & ax[127];
        wire nb = is_signed & bx[127];
        wire [127:0] ma = na ? -ax : ax;
        wire [127:0] mb = nb ? -bx : bx;
        reg  neg_r;
        wire [255:0] pm;

        always @(posedge clk or negedge rst_n)
            if (!rst_n) neg_r <= 0;
            else if (start && !busy) neg_r <= na ^ nb;

        mul_seq core (.clk(clk), .rst_n(rst_n), .start(start), .w(w),
                      .a(ma), .b(mb), .busy(busy), .done(done), .p(pm));
        assign product = neg_r ? -pm : pm;
    end
    endgenerate
endmodule

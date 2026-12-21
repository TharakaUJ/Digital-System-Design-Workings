module div_top #(parameter ARCH = 1) (
    input              clk,
    input              rst_n,
    input              start,
    input      [2:0]   width_sel,
    input              is_signed,
    input      [127:0] dividend,
    input      [127:0] divisor,
    output             busy,
    output             done,
    output     [127:0] quotient,
    output     [127:0] remainder,
    output             div_by_zero
);
    wire [7:0]   w;
    wire [127:0] ax, bx;
    width_decode wd (.sel(width_sel), .w(w));
    ext128 ea (.x(dividend), .sel(width_sel), .sgn(is_signed), .y(ax));
    ext128 eb (.x(divisor),  .sel(width_sel), .sgn(is_signed), .y(bx));

    wire na = is_signed & ax[127];
    wire nb = is_signed & bx[127];
    wire [127:0] ma = na ? -ax : ax;
    wire [127:0] mb = nb ? -bx : bx;

    reg         na_r, nb_r, dz_r, sg_r;
    reg [2:0]   sel_r;
    reg [127:0] ax_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            na_r <= 0; nb_r <= 0; dz_r <= 0; sg_r <= 0; sel_r <= 0; ax_r <= 0;
        end else if (start && !busy) begin
            na_r <= na; nb_r <= nb; dz_r <= (bx == 128'd0);
            sg_r <= is_signed; sel_r <= width_sel; ax_r <= ax;
        end
    end

    wire [127:0] qm, rm;
    generate
        if (ARCH == 1) begin : g_fast
            div_radix4 core (.clk(clk), .rst_n(rst_n), .start(start), .w(w),
                             .n(ma), .d(mb), .busy(busy), .done(done), .q(qm), .r(rm));
        end else begin : g_small
            div_restoring core (.clk(clk), .rst_n(rst_n), .start(start), .w(w),
                                .n(ma), .d(mb), .busy(busy), .done(done), .q(qm), .r(rm));
        end
    endgenerate

    wire [127:0] qs = (na_r ^ nb_r) ? -qm : qm;
    wire [127:0] rs = na_r ? -rm : rm;
    wire [127:0] q_n, r_n, q_dz;
    ext128 eq (.x(qs),         .sel(sel_r), .sgn(sg_r), .y(q_n));
    ext128 er (.x(rs),         .sel(sel_r), .sgn(sg_r), .y(r_n));
    ext128 ez (.x({128{1'b1}}),.sel(sel_r), .sgn(sg_r), .y(q_dz));

    assign quotient    = dz_r ? q_dz : q_n;
    assign remainder   = dz_r ? ax_r : r_n;
    assign div_by_zero = dz_r;
endmodule

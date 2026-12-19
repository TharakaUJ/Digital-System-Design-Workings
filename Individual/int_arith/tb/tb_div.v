`timescale 1ns/1ps
// Self-checking testbench: both divider architectures vs. behavioural '/' '%'
module tb_div;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg start = 0; reg [2:0] sel = 0; reg sgn = 0; reg [127:0] a = 0, b = 1;
    wire busy0, done0, busy1, done1, z0, z1;
    wire [127:0] q0, r0, q1, r1;

    div_top #(.ARCH(0)) d0 (clk, rst_n, start, sel, sgn, a, b, busy0, done0, q0, r0, z0);
    div_top #(.ARCH(1)) d1 (clk, rst_n, start, sel, sgn, a, b, busy1, done1, q1, r1, z1);

    integer errors = 0, tests = 0, lat0, lat1;

    function [127:0] extf; input [2:0] s; input g; input [127:0] x;
        reg [127:0] m; integer w;
        begin
            case (s) 0: w = 8; 1: w = 16; 2: w = 32; 3: w = 64; default: w = 128; endcase
            m = (w == 128) ? x : (x & ((128'd1 << w) - 1));
            if (g && m[w-1] && w != 128) m = m | (~((128'd1 << w) - 1));
            extf = m;
        end
    endfunction

    // reference unsigned long division (bit-serial; avoids slow wide '/' in the simulator)
    function [255:0] udiv; input [127:0] n, d;
        reg [128:0] rem; reg [127:0] qq; integer i;
        begin
            rem = 0; qq = 0;
            for (i = 127; i >= 0; i = i - 1) begin
                rem = {rem[127:0], n[i]};
                if (rem >= {1'b0, d}) begin rem = rem - {1'b0, d}; qq[i] = 1'b1; end
            end
            udiv = {qq, rem[127:0]};
        end
    endfunction

    // returns {quotient, remainder}
    function [255:0] gold; input [2:0] s; input g; input [127:0] x, y;
        reg [127:0] ax, bx, mn, qq, rr, ma, mb; reg [255:0] u; integer w; reg na, nb;
        begin
            case (s) 0: w = 8; 1: w = 16; 2: w = 32; 3: w = 64; default: w = 128; endcase
            ax = extf(s, g, x); bx = extf(s, g, y);
            mn = extf(s, 1'b1, 128'd1 << (w-1));
            if (bx == 0) begin
                qq = extf(s, g, {128{1'b1}}); rr = ax;
            end else if (g && ax == mn && bx == {128{1'b1}}) begin
                qq = ax; rr = 0;                       // MIN / -1 wraps
            end else begin
                na = g & ax[127]; nb = g & bx[127];
                ma = na ? (~ax + 128'd1) : ax; mb = nb ? (~bx + 128'd1) : bx;
                u  = udiv(ma, mb);
                qq = (na ^ nb) ? (~u[255:128] + 128'd1) : u[255:128];
                rr = na ? (~u[127:0] + 128'd1) : u[127:0];
            end
            gold = {qq, rr};
        end
    endfunction

    task run; input [2:0] s; input g; input [127:0] x, y;
        reg [255:0] e; reg [127:0] qa, ra, qb, rb; reg g0, g1; integer c;
        begin
            @(negedge clk); sel = s; sgn = g; a = x; b = y; start = 1;
            @(negedge clk); start = 0;
            g0 = 0; g1 = 0; c = 1;
            while (!(g0 && g1) && c < 400) begin
                if (done0 && !g0) begin g0 = 1; qa = q0; ra = r0; lat0 = c; end
                if (done1 && !g1) begin g1 = 1; qb = q1; rb = r1; lat1 = c; end
                if (!(g0 && g1)) begin @(negedge clk); c = c + 1; end
            end
            e = gold(s, g, x, y); tests = tests + 1;
            if (!(g0 && g1) || {qa, ra} !== e || {qb, rb} !== e) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("FAIL sel=%0d sgn=%0d n=%h d=%h exp q=%h r=%h | restoring q=%h r=%h | radix4 q=%h r=%h",
                             s, g, x, y, e[255:128], e[127:0], qa, ra, qb, rb);
            end
        end
    endtask

    function [127:0] rnd; input integer dummy; reg [127:0] v; integer k;
        begin
            v = {$urandom, $urandom, $urandom, $urandom};
            k = $urandom % 129;
            rnd = (k >= 128) ? 128'd0 : (v >> k);
            if ($urandom % 4 == 0) rnd = v;
        end
    endfunction

    integer s, g, t, ci, cj;
    reg [127:0] corner [0:7];
    initial begin
        corner[0] = 0; corner[1] = 1; corner[2] = {128{1'b1}}; corner[3] = 128'h80;
        corner[4] = 128'h7f; corner[5] = 128'h8000; corner[6] = 128'h80000000;
        corner[7] = 128'h8000000000000000;
        #20 rst_n = 1;
        for (s = 0; s < 5; s = s + 1)
            for (g = 0; g < 2; g = g + 1) begin
                for (ci = 0; ci < 8; ci = ci + 1)
                    for (cj = 0; cj < 8; cj = cj + 1) run(s, g, corner[ci], corner[cj]);
                for (t = 0; t < 300; t = t + 1) run(s, g, rnd(0), rnd(0));
                $display("width_sel=%0d signed=%0d : latency  restoring=%0d cycles  radix4=%0d cycles",
                         s, g, lat0, lat1);
            end
        $display("----\nDIV: %0d tests, %0d errors  => %s", tests, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

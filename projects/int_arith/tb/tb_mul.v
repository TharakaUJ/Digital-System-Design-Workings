`timescale 1ns/1ps
// Self-checking testbench: both multiplier architectures vs. behavioural '*'
module tb_mul;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg start = 0; reg [2:0] sel = 0; reg sgn = 0; reg [127:0] a = 0, b = 0;
    wire busy0, done0, busy1, done1; wire [255:0] p0, p1;

    mul_top #(.ARCH(0)) d0 (clk, rst_n, start, sel, sgn, a, b, busy0, done0, p0);
    mul_top #(.ARCH(1)) d1 (clk, rst_n, start, sel, sgn, a, b, busy1, done1, p1);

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

    function [255:0] gold; input [2:0] s; input g; input [127:0] x, y;
        reg [127:0] ax, bx; reg signed [255:0] sa, sb;
        begin
            ax = extf(s, g, x); bx = extf(s, g, y);
            if (g) begin
                sa = {{128{ax[127]}}, ax}; sb = {{128{bx[127]}}, bx};
                gold = sa * sb;
            end else gold = {128'b0, ax} * {128'b0, bx};
        end
    endfunction

    task run; input [2:0] s; input g; input [127:0] x, y;
        reg [255:0] r0, r1, e; reg g0, g1; integer c;
        begin
            @(negedge clk); sel = s; sgn = g; a = x; b = y; start = 1;
            @(negedge clk); start = 0;
            g0 = 0; g1 = 0; c = 1;
            while (!(g0 && g1) && c < 400) begin
                if (done0 && !g0) begin g0 = 1; r0 = p0; lat0 = c; end
                if (done1 && !g1) begin g1 = 1; r1 = p1; lat1 = c; end
                if (!(g0 && g1)) begin @(negedge clk); c = c + 1; end
            end
            e = gold(s, g, x, y); tests = tests + 1;
            if (!(g0 && g1) || r0 !== e || r1 !== e) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("FAIL sel=%0d sgn=%0d a=%h b=%h exp=%h seq=%h booth=%h",
                             s, g, x, y, e, r0, r1);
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
                $display("width_sel=%0d signed=%0d : latency  seq=%0d cycles  booth=%0d cycles",
                         s, g, lat0, lat1);
            end
        $display("----\nMUL: %0d tests, %0d errors  => %s", tests, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

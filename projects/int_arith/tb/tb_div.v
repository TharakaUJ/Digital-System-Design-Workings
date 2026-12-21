`timescale 1ns/1ps
// Self-checking testbench: both divider architectures vs. a reference model
//
//   (no plusargs)  full regression: corner cases + 300 random pairs for every
//                  width (8..128) x signed/unsigned, no waveform
//   +demo          a few readable cases (incl. divide by zero and MIN/-1),
//                  waveform in build/div.vcd (layout: waves/div.gtkw)
//   +calc +w=16 +signed=1 +a=-1000 +b=7
//                  one division of your choice, with waveform
module tb_div;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg start = 0; reg [2:0] sel = 0; reg sgn = 0; reg [127:0] a = 0, b = 1;
    wire busy0, done0, busy1, done1, z0, z1;
    wire [127:0] q0, r0, q1, r1;

    div_top #(.ARCH(0)) d0 (clk, rst_n, start, sel, sgn, a, b, busy0, done0, q0, r0, z0);  // small
    div_top #(.ARCH(1)) d1 (clk, rst_n, start, sel, sgn, a, b, busy1, done1, q1, r1, z1);  // fast

    integer errors = 0, tests = 0, lat0, lat1;
    reg     verbose = 0;

    // --- for the waveform (signed decimal in GTKWave)
    wire [7:0]   width_bits = (sel == 0) ? 8 : (sel == 1) ? 16 : (sel == 2) ? 32 : (sel == 3) ? 64 : 128;
    wire [127:0] a_eff = extf(sel, sgn, a);
    wire [127:0] b_eff = extf(sel, sgn, b);
    reg  [127:0] exp_q = 0, exp_r = 0;
    integer      cycle = 0;
    always @(posedge clk) cycle <= cycle + 1;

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
        reg [255:0] e; reg [127:0] qa, ra, qb, rb; reg g0, g1, zb; integer c; reg ok;
        begin
            @(negedge clk); sel = s; sgn = g; a = x; b = y; start = 1;
            e = gold(s, g, x, y); exp_q = e[255:128]; exp_r = e[127:0];
            @(negedge clk); start = 0;
            g0 = 0; g1 = 0; c = 1;
            while (!(g0 && g1) && c < 400) begin
                if (done0 && !g0) begin g0 = 1; qa = q0; ra = r0; lat0 = c; end
                if (done1 && !g1) begin g1 = 1; qb = q1; rb = r1; zb = z1; lat1 = c; end
                if (!(g0 && g1)) begin @(negedge clk); c = c + 1; end
            end
            tests = tests + 1;
            ok = (g0 && g1 && {qa, ra} === e && {qb, rb} === e);
            if (!ok) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("FAIL sel=%0d sgn=%0d n=%h d=%h exp q=%h r=%h | restoring q=%h r=%h | radix4 q=%h r=%h",
                             s, g, x, y, e[255:128], e[127:0], qa, ra, qb, rb);
            end
            if (verbose) begin
                if (g)
                    $display("%3d-bit signed   : %0d / %0d = %0d  remainder %0d", width_bits,
                             $signed(a_eff), $signed(b_eff), $signed(qb), $signed(rb));
                else
                    $display("%3d-bit unsigned : %0d / %0d = %0d  remainder %0d", width_bits,
                             a_eff, b_eff, qb, rb);
                if (zb) $display("                   div_by_zero = 1 (quotient all ones, remainder = dividend)");
                $display("                   fast (radix-4) %0d cycles, small (restoring) %0d cycles  %s",
                         lat1, lat0, ok ? "[match]" : "[MISMATCH]");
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

    function [2:0] w2sel; input integer w;
        w2sel = (w <= 8) ? 0 : (w <= 16) ? 1 : (w <= 32) ? 2 : (w <= 64) ? 3 : 4;
    endfunction

    integer s, g, t, ci, cj, cw, cs;
    reg [127:0] corner [0:7];
    reg [127:0] ca, cb;
    initial begin
        corner[0] = 0; corner[1] = 1; corner[2] = {128{1'b1}}; corner[3] = 128'h80;
        corner[4] = 128'h7f; corner[5] = 128'h8000; corner[6] = 128'h80000000;
        corner[7] = 128'h8000000000000000;

        if ($test$plusargs("demo") || $test$plusargs("calc")) begin
            $dumpfile("build/div.vcd");
            $dumpvars(0, tb_div);            // the whole design
            verbose = 1;
            #20 rst_n = 1;
            if ($test$plusargs("calc")) begin
                cw = 32; cs = 0; ca = 100; cb = 7;
                void'($value$plusargs("w=%d", cw));
                void'($value$plusargs("signed=%d", cs));
                void'($value$plusargs("a=%d", ca));
                void'($value$plusargs("b=%d", cb));
                run(w2sel(cw), cs != 0, ca, cb);
            end else begin
                run(0, 0, 200, 7);
                run(0, 1, -100, 7);
                run(1, 1, 30000, -123);
                run(2, 0, 4000000000, 65537);
                run(3, 1, -64'd9000000000000000000, 64'd1000000007);
                run(4, 0, {128{1'b1}}, 128'd10);
                run(2, 0, 12345, 0);            // divide by zero
                run(0, 1, -128, -1);            // signed overflow MIN / -1
            end
            repeat (3) @(negedge clk);
            $display("Waveform: build/div.vcd   (%0d run, %0d mismatches)", tests, errors);
            $finish;
        end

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

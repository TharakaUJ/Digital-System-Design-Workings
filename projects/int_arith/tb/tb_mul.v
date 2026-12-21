`timescale 1ns/1ps
// Self-checking testbench: both multiplier architectures vs. behavioural '*'
//
//   (no plusargs)  full regression: corner cases + 300 random pairs for every
//                  width (8..128) x signed/unsigned, no waveform
//   +demo          a few readable cases, printed in decimal, waveform in
//                  build/mul.vcd (layout: waves/mul.gtkw)
//   +calc +w=32 +signed=1 +a=-1234 +b=5678
//                  one multiplication of your choice, with waveform
module tb_mul;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg start = 0; reg [2:0] sel = 0; reg sgn = 0; reg [127:0] a = 0, b = 0;
    wire busy0, done0, busy1, done1; wire [255:0] p0, p1;

    mul_top #(.ARCH(0)) d0 (clk, rst_n, start, sel, sgn, a, b, busy0, done0, p0);   // small
    mul_top #(.ARCH(1)) d1 (clk, rst_n, start, sel, sgn, a, b, busy1, done1, p1);   // fast

    integer errors = 0, tests = 0, lat0, lat1;
    reg     verbose = 0;

    // --- for the waveform: operands as the hardware sees them, and the
    //     expected product, all shown as signed decimal in GTKWave
    wire [7:0]   width_bits = (sel == 0) ? 8 : (sel == 1) ? 16 : (sel == 2) ? 32 : (sel == 3) ? 64 : 128;
    wire [127:0] a_eff = extf(sel, sgn, a);
    wire [127:0] b_eff = extf(sel, sgn, b);
    reg  [255:0] expected = 0;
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
        reg [255:0] r0, r1, e; reg g0, g1; integer c; reg ok;
        begin
            @(negedge clk); sel = s; sgn = g; a = x; b = y; start = 1;
            expected = gold(s, g, x, y);
            @(negedge clk); start = 0;
            g0 = 0; g1 = 0; c = 1;
            while (!(g0 && g1) && c < 400) begin
                if (done0 && !g0) begin g0 = 1; r0 = p0; lat0 = c; end
                if (done1 && !g1) begin g1 = 1; r1 = p1; lat1 = c; end
                if (!(g0 && g1)) begin @(negedge clk); c = c + 1; end
            end
            e = expected; tests = tests + 1;
            ok = (g0 && g1 && r0 === e && r1 === e);
            if (!ok) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("FAIL sel=%0d sgn=%0d a=%h b=%h exp=%h seq=%h booth=%h",
                             s, g, x, y, e, r0, r1);
            end
            if (verbose) begin
                if (g)
                    $display("%3d-bit signed   : %0d x %0d = %0d", width_bits,
                             $signed(a_eff), $signed(b_eff), $signed(r1));
                else
                    $display("%3d-bit unsigned : %0d x %0d = %0d", width_bits, a_eff, b_eff, r1);
                $display("                   hex %0h", r1 & ((256'd1 << (2*width_bits)) - 256'd1));
                $display("                   fast (Booth) %0d cycles, small (shift-add) %0d cycles  %s",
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
            $dumpfile("build/mul.vcd");
            $dumpvars(0, tb_mul);            // the whole design
            verbose = 1;
            #20 rst_n = 1;
            if ($test$plusargs("calc")) begin
                cw = 32; cs = 0; ca = 6; cb = 7;
                void'($value$plusargs("w=%d", cw));
                void'($value$plusargs("signed=%d", cs));
                void'($value$plusargs("a=%d", ca));
                void'($value$plusargs("b=%d", cb));
                run(w2sel(cw), cs != 0, ca, cb);
            end else begin
                run(0, 0, 200, 15);
                run(0, 1, -7, 9);
                run(1, 1, -300, 250);
                run(2, 0, 123456, 654321);
                run(3, 1, -64'd1000000007, 64'd998244353);
                run(4, 0, {128{1'b1}}, {128{1'b1}});
            end
            repeat (3) @(negedge clk);
            $display("Waveform: build/mul.vcd   (%0d run, %0d mismatches)", tests, errors);
            $finish;
        end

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

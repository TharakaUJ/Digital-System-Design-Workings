`timescale 1ns/1ps
// Self-checking testbench for the 3x3 / 5x5 / 7x7 matrix multiplier
//
//   (no plusargs)  regression: 30 random matrix pairs per size, full 8-bit
//                  range (incl. -128), no waveform
//   +demo          3x3, 5x5 and 7x7 products fed on three consecutive clocks
//                  (shows 1 matrix / clock throughput), matrices printed,
//                  waveform in build/matmul.vcd (layout: waves/matmul.gtkw)
//   +calc +n=5 [+seed=7]
//                  one NxN product of random small matrices (-9..9), printed
module tb_matmul;
    localparam DW = 8, AW = 2*DW + 3;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg in_valid = 0; reg [1:0] size_sel = 0;
    reg  [49*DW-1:0] a_flat = 0, b_flat = 0;
    wire [49*AW-1:0] c_flat; wire out_valid;

    matmul #(.DW(DW)) dut (clk, rst_n, in_valid, size_sel, a_flat, b_flat, out_valid, c_flat);

    integer errors = 0, tests = 0;
    integer cycle = 0;
    always @(posedge clk) cycle <= cycle + 1;

    // ---- every element of A, B and C as its own signal (for the waveform; the
    //      7x7 frame: for a 3x3 or 5x5 product the extra rows/columns are 0)
    wire signed [DW-1:0] A_0_0 = a_flat[0*DW +: DW], A_0_1 = a_flat[1*DW +: DW], A_0_2 = a_flat[2*DW +: DW], A_0_3 = a_flat[3*DW +: DW], A_0_4 = a_flat[4*DW +: DW], A_0_5 = a_flat[5*DW +: DW], A_0_6 = a_flat[6*DW +: DW];
    wire signed [DW-1:0] A_1_0 = a_flat[7*DW +: DW], A_1_1 = a_flat[8*DW +: DW], A_1_2 = a_flat[9*DW +: DW], A_1_3 = a_flat[10*DW +: DW], A_1_4 = a_flat[11*DW +: DW], A_1_5 = a_flat[12*DW +: DW], A_1_6 = a_flat[13*DW +: DW];
    wire signed [DW-1:0] A_2_0 = a_flat[14*DW +: DW], A_2_1 = a_flat[15*DW +: DW], A_2_2 = a_flat[16*DW +: DW], A_2_3 = a_flat[17*DW +: DW], A_2_4 = a_flat[18*DW +: DW], A_2_5 = a_flat[19*DW +: DW], A_2_6 = a_flat[20*DW +: DW];
    wire signed [DW-1:0] A_3_0 = a_flat[21*DW +: DW], A_3_1 = a_flat[22*DW +: DW], A_3_2 = a_flat[23*DW +: DW], A_3_3 = a_flat[24*DW +: DW], A_3_4 = a_flat[25*DW +: DW], A_3_5 = a_flat[26*DW +: DW], A_3_6 = a_flat[27*DW +: DW];
    wire signed [DW-1:0] A_4_0 = a_flat[28*DW +: DW], A_4_1 = a_flat[29*DW +: DW], A_4_2 = a_flat[30*DW +: DW], A_4_3 = a_flat[31*DW +: DW], A_4_4 = a_flat[32*DW +: DW], A_4_5 = a_flat[33*DW +: DW], A_4_6 = a_flat[34*DW +: DW];
    wire signed [DW-1:0] A_5_0 = a_flat[35*DW +: DW], A_5_1 = a_flat[36*DW +: DW], A_5_2 = a_flat[37*DW +: DW], A_5_3 = a_flat[38*DW +: DW], A_5_4 = a_flat[39*DW +: DW], A_5_5 = a_flat[40*DW +: DW], A_5_6 = a_flat[41*DW +: DW];
    wire signed [DW-1:0] A_6_0 = a_flat[42*DW +: DW], A_6_1 = a_flat[43*DW +: DW], A_6_2 = a_flat[44*DW +: DW], A_6_3 = a_flat[45*DW +: DW], A_6_4 = a_flat[46*DW +: DW], A_6_5 = a_flat[47*DW +: DW], A_6_6 = a_flat[48*DW +: DW];
    wire signed [DW-1:0] B_0_0 = b_flat[0*DW +: DW], B_0_1 = b_flat[1*DW +: DW], B_0_2 = b_flat[2*DW +: DW], B_0_3 = b_flat[3*DW +: DW], B_0_4 = b_flat[4*DW +: DW], B_0_5 = b_flat[5*DW +: DW], B_0_6 = b_flat[6*DW +: DW];
    wire signed [DW-1:0] B_1_0 = b_flat[7*DW +: DW], B_1_1 = b_flat[8*DW +: DW], B_1_2 = b_flat[9*DW +: DW], B_1_3 = b_flat[10*DW +: DW], B_1_4 = b_flat[11*DW +: DW], B_1_5 = b_flat[12*DW +: DW], B_1_6 = b_flat[13*DW +: DW];
    wire signed [DW-1:0] B_2_0 = b_flat[14*DW +: DW], B_2_1 = b_flat[15*DW +: DW], B_2_2 = b_flat[16*DW +: DW], B_2_3 = b_flat[17*DW +: DW], B_2_4 = b_flat[18*DW +: DW], B_2_5 = b_flat[19*DW +: DW], B_2_6 = b_flat[20*DW +: DW];
    wire signed [DW-1:0] B_3_0 = b_flat[21*DW +: DW], B_3_1 = b_flat[22*DW +: DW], B_3_2 = b_flat[23*DW +: DW], B_3_3 = b_flat[24*DW +: DW], B_3_4 = b_flat[25*DW +: DW], B_3_5 = b_flat[26*DW +: DW], B_3_6 = b_flat[27*DW +: DW];
    wire signed [DW-1:0] B_4_0 = b_flat[28*DW +: DW], B_4_1 = b_flat[29*DW +: DW], B_4_2 = b_flat[30*DW +: DW], B_4_3 = b_flat[31*DW +: DW], B_4_4 = b_flat[32*DW +: DW], B_4_5 = b_flat[33*DW +: DW], B_4_6 = b_flat[34*DW +: DW];
    wire signed [DW-1:0] B_5_0 = b_flat[35*DW +: DW], B_5_1 = b_flat[36*DW +: DW], B_5_2 = b_flat[37*DW +: DW], B_5_3 = b_flat[38*DW +: DW], B_5_4 = b_flat[39*DW +: DW], B_5_5 = b_flat[40*DW +: DW], B_5_6 = b_flat[41*DW +: DW];
    wire signed [DW-1:0] B_6_0 = b_flat[42*DW +: DW], B_6_1 = b_flat[43*DW +: DW], B_6_2 = b_flat[44*DW +: DW], B_6_3 = b_flat[45*DW +: DW], B_6_4 = b_flat[46*DW +: DW], B_6_5 = b_flat[47*DW +: DW], B_6_6 = b_flat[48*DW +: DW];
    wire signed [AW-1:0] C_0_0 = c_flat[0*AW +: AW], C_0_1 = c_flat[1*AW +: AW], C_0_2 = c_flat[2*AW +: AW], C_0_3 = c_flat[3*AW +: AW], C_0_4 = c_flat[4*AW +: AW], C_0_5 = c_flat[5*AW +: AW], C_0_6 = c_flat[6*AW +: AW];
    wire signed [AW-1:0] C_1_0 = c_flat[7*AW +: AW], C_1_1 = c_flat[8*AW +: AW], C_1_2 = c_flat[9*AW +: AW], C_1_3 = c_flat[10*AW +: AW], C_1_4 = c_flat[11*AW +: AW], C_1_5 = c_flat[12*AW +: AW], C_1_6 = c_flat[13*AW +: AW];
    wire signed [AW-1:0] C_2_0 = c_flat[14*AW +: AW], C_2_1 = c_flat[15*AW +: AW], C_2_2 = c_flat[16*AW +: AW], C_2_3 = c_flat[17*AW +: AW], C_2_4 = c_flat[18*AW +: AW], C_2_5 = c_flat[19*AW +: AW], C_2_6 = c_flat[20*AW +: AW];
    wire signed [AW-1:0] C_3_0 = c_flat[21*AW +: AW], C_3_1 = c_flat[22*AW +: AW], C_3_2 = c_flat[23*AW +: AW], C_3_3 = c_flat[24*AW +: AW], C_3_4 = c_flat[25*AW +: AW], C_3_5 = c_flat[26*AW +: AW], C_3_6 = c_flat[27*AW +: AW];
    wire signed [AW-1:0] C_4_0 = c_flat[28*AW +: AW], C_4_1 = c_flat[29*AW +: AW], C_4_2 = c_flat[30*AW +: AW], C_4_3 = c_flat[31*AW +: AW], C_4_4 = c_flat[32*AW +: AW], C_4_5 = c_flat[33*AW +: AW], C_4_6 = c_flat[34*AW +: AW];
    wire signed [AW-1:0] C_5_0 = c_flat[35*AW +: AW], C_5_1 = c_flat[36*AW +: AW], C_5_2 = c_flat[37*AW +: AW], C_5_3 = c_flat[38*AW +: AW], C_5_4 = c_flat[39*AW +: AW], C_5_5 = c_flat[40*AW +: AW], C_5_6 = c_flat[41*AW +: AW];
    wire signed [AW-1:0] C_6_0 = c_flat[42*AW +: AW], C_6_1 = c_flat[43*AW +: AW], C_6_2 = c_flat[44*AW +: AW], C_6_3 = c_flat[45*AW +: AW], C_6_4 = c_flat[46*AW +: AW], C_6_5 = c_flat[47*AW +: AW], C_6_6 = c_flat[48*AW +: AW];

    // ---------------------------------------------------------------- regression
    task trial; input [1:0] s;
        integer n, i, j, k, lat;
        reg signed [AW-1:0] acc, got;
        reg signed [DW-1:0] ma [0:48]; reg signed [DW-1:0] mb [0:48];
        begin
            n = 3 + 2*s;
            for (i = 0; i < 49; i = i + 1) begin
                ma[i] = $urandom; mb[i] = $urandom;
                if ($urandom % 8 == 0) begin ma[i] = 8'sh80; mb[i] = 8'sh80; end
                a_flat[i*DW +: DW] = ma[i]; b_flat[i*DW +: DW] = mb[i];
            end
            @(negedge clk); size_sel = s; in_valid = 1;
            @(negedge clk); in_valid = 0; lat = 1;
            while (!out_valid && lat < 10) begin @(negedge clk); lat = lat + 1; end
            for (i = 0; i < 7; i = i + 1)
                for (j = 0; j < 7; j = j + 1) begin
                    acc = 0;
                    if (i < n && j < n)
                        for (k = 0; k < n; k = k + 1) acc = acc + ma[i*7+k] * mb[k*7+j];
                    got = c_flat[(i*7+j)*AW +: AW];
                    tests = tests + 1;
                    if (got !== acc || !out_valid || lat != 3) begin
                        errors = errors + 1;
                        if (errors < 10) $display("FAIL n=%0d C[%0d][%0d] exp=%0d got=%0d lat=%0d",
                                                  n, i, j, acc, got, lat);
                    end
                end
        end
    endtask

    // ---------------------------------------------------------------- demo / calc
    // Up to three jobs in flight; job q holds A, B and the size.
    reg signed [DW-1:0] ja [0:2][0:48];
    reg signed [DW-1:0] jb [0:2][0:48];
    integer             jn [0:2];
    integer             seed = 1;

    task make_job; input integer q, n, mode;   // mode 0: random -9..9, 1: counting
        integer i, j;
        begin
            jn[q] = n;
            for (i = 0; i < 7; i = i + 1)
                for (j = 0; j < 7; j = j + 1) begin
                    ja[q][i*7+j] = 0; jb[q][i*7+j] = 0;
                    if (i < n && j < n) begin
                        if (mode == 1) begin
                            ja[q][i*7+j] = i*n + j + 1;              // 1 2 3 / 4 5 6 / 7 8 9
                            jb[q][i*7+j] = (i == j) ? 2 : (i + j == n-1) ? -1 : 0;
                        end else begin
                            ja[q][i*7+j] = ($random(seed) % 10);
                            jb[q][i*7+j] = ($random(seed) % 10);
                        end
                    end
                end
        end
    endtask

    task drive_job; input integer q;
        integer i;
        begin
            for (i = 0; i < 49; i = i + 1) begin
                a_flat[i*DW +: DW] = ja[q][i]; b_flat[i*DW +: DW] = jb[q][i];
            end
            size_sel = (jn[q] == 3) ? 0 : (jn[q] == 5) ? 1 : 2;
            in_valid = 1;
        end
    endtask

    task print_mat; input [8*2-1:0] name; input integer q, which;   // which 0:A 1:B 2:C
        integer i, j;
        begin
            $display("  %s =", name);
            for (i = 0; i < jn[q]; i = i + 1) begin
                $write("     ");
                for (j = 0; j < jn[q]; j = j + 1)
                    if (which == 0)      $write(" %5d", ja[q][i*7+j]);
                    else if (which == 1) $write(" %5d", jb[q][i*7+j]);
                    else                 $write(" %5d", $signed(c_flat[(i*7+j)*AW +: AW]));
                $write("\n");
            end
        end
    endtask

    task check_job; input integer q, lat;
        integer i, j, k, bad;
        reg signed [AW-1:0] acc, got;
        begin
            bad = 0;
            for (i = 0; i < 7; i = i + 1)
                for (j = 0; j < 7; j = j + 1) begin
                    acc = 0;
                    if (i < jn[q] && j < jn[q])
                        for (k = 0; k < jn[q]; k = k + 1) acc = acc + ja[q][i*7+k] * jb[q][k*7+j];
                    got = c_flat[(i*7+j)*AW +: AW];
                    tests = tests + 1;
                    if (got !== acc) begin bad = bad + 1; errors = errors + 1; end
                end
            $display("%0dx%0d product, out_valid at cycle %0d (latency %0d) %s",
                     jn[q], jn[q], cycle, lat, bad == 0 ? "[match]" : "[MISMATCH]");
            print_mat("A", q, 0); print_mat("B", q, 1); print_mat("C", q, 2);
        end
    endtask

    integer t, s, q, nj, cn, lat;
    initial begin
        if ($test$plusargs("demo") || $test$plusargs("calc")) begin
            $dumpfile("build/matmul.vcd");
            $dumpvars(0, tb_matmul);            // the whole design
            void'($value$plusargs("seed=%d", seed));
            if ($test$plusargs("calc")) begin
                cn = 3;
                void'($value$plusargs("n=%d", cn));
                if (cn != 3 && cn != 5 && cn != 7) begin
                    $display("N must be 3, 5 or 7"); $finish;
                end
                make_job(0, cn, 0); nj = 1;
            end else begin
                make_job(0, 3, 1); make_job(1, 5, 0); make_job(2, 7, 0); nj = 3;
                $display("Three products fed on three consecutive clocks:");
            end
            #20 rst_n = 1;
            @(negedge clk);
            for (q = 0; q < nj; q = q + 1) begin drive_job(q); @(negedge clk); end
            in_valid = 0;
            // results come out on consecutive clocks too
            lat = nj;
            q = 0;
            while (q < nj && lat < 20) begin
                if (out_valid) begin check_job(q, lat - q); q = q + 1; end
                @(negedge clk); lat = lat + 1;
            end
            repeat (2) @(negedge clk);
            $display("Waveform: build/matmul.vcd   (%0d element checks, %0d errors)", tests, errors);
            $finish;
        end

        #20 rst_n = 1;
        for (s = 0; s < 3; s = s + 1) begin
            for (t = 0; t < 30; t = t + 1) trial(s);
            $display("size %0dx%0d done (latency 3 cycles, 1 matrix/clock throughput)", 3+2*s, 3+2*s);
        end
        $display("----\nMATMUL: %0d element checks, %0d errors  => %s", tests, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

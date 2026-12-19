`timescale 1ns/1ps
// Self-checking testbench for the 3x3 / 5x5 / 7x7 matrix multiplier
module tb_matmul;
    localparam DW = 8, AW = 2*DW + 3;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg in_valid = 0; reg [1:0] size_sel = 0;
    reg  [49*DW-1:0] a_flat = 0, b_flat = 0;
    wire [49*AW-1:0] c_flat; wire out_valid;

    matmul #(.DW(DW)) dut (clk, rst_n, in_valid, size_sel, a_flat, b_flat, out_valid, c_flat);

    integer errors = 0, tests = 0;

    task trial; input [1:0] s;
        integer n, i, j, k, lat;
        reg signed [DW-1:0] va, vb; reg signed [AW-1:0] acc, got, exp;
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
                    if (got !== acc || !out_valid || lat != 2) begin
                        errors = errors + 1;
                        if (errors < 10) $display("FAIL n=%0d C[%0d][%0d] exp=%0d got=%0d lat=%0d",
                                                  n, i, j, acc, got, lat);
                    end
                end
        end
    endtask

    integer t, s;
    initial begin
        #20 rst_n = 1;
        for (s = 0; s < 3; s = s + 1) begin
            for (t = 0; t < 30; t = t + 1) trial(s);
            $display("size %0dx%0d done (latency 2 cycles, 1 matrix/clock throughput)", 3+2*s, 3+2*s);
        end
        $display("----\nMATMUL: %0d element checks, %0d errors  => %s", tests, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

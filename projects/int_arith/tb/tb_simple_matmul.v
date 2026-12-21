`timescale 1ns/1ps
// Simple matrix multiplier demo.  Run:  make demo TEST=simple_matmul
// Edit the block marked "CHANGE THESE" at the bottom: the size N and the
// matrices A and B (8-bit signed numbers, -128..127).
module tb_simple_matmul;
    reg clk = 0;
    always #5 clk = ~clk;                       // 100 MHz clock (10 ns)

    reg            rst_n = 0, in_valid = 0;
    reg  [1:0]     size_sel = 0;                // 0: 3x3   1: 5x5   2: 7x7
    reg  [391:0]   a_flat = 0, b_flat = 0;      // 7x7 frame of 8-bit elements
    wire [930:0]   c_flat;                      // 7x7 frame of 19-bit results
    wire           out_valid;

    matmul #(.DW(8)) dut (.clk(clk), .rst_n(rst_n), .in_valid(in_valid), .size_sel(size_sel),
                          .a_flat(a_flat), .b_flat(b_flat), .out_valid(out_valid), .c_flat(c_flat));

    integer A [0:6][0:6];                       // the matrices, A[row][column]
    integer B [0:6][0:6];
    integer N, i, j, k, cycles, errors;
    integer sum, got;

    // ---- every element of A, B and C as its own signal (for the waveform; the
    //      7x7 frame: for a 3x3 or 5x5 product the extra rows/columns are 0)
    wire signed [8-1:0] A_0_0 = a_flat[0*8 +: 8], A_0_1 = a_flat[1*8 +: 8], A_0_2 = a_flat[2*8 +: 8], A_0_3 = a_flat[3*8 +: 8], A_0_4 = a_flat[4*8 +: 8], A_0_5 = a_flat[5*8 +: 8], A_0_6 = a_flat[6*8 +: 8];
    wire signed [8-1:0] A_1_0 = a_flat[7*8 +: 8], A_1_1 = a_flat[8*8 +: 8], A_1_2 = a_flat[9*8 +: 8], A_1_3 = a_flat[10*8 +: 8], A_1_4 = a_flat[11*8 +: 8], A_1_5 = a_flat[12*8 +: 8], A_1_6 = a_flat[13*8 +: 8];
    wire signed [8-1:0] A_2_0 = a_flat[14*8 +: 8], A_2_1 = a_flat[15*8 +: 8], A_2_2 = a_flat[16*8 +: 8], A_2_3 = a_flat[17*8 +: 8], A_2_4 = a_flat[18*8 +: 8], A_2_5 = a_flat[19*8 +: 8], A_2_6 = a_flat[20*8 +: 8];
    wire signed [8-1:0] A_3_0 = a_flat[21*8 +: 8], A_3_1 = a_flat[22*8 +: 8], A_3_2 = a_flat[23*8 +: 8], A_3_3 = a_flat[24*8 +: 8], A_3_4 = a_flat[25*8 +: 8], A_3_5 = a_flat[26*8 +: 8], A_3_6 = a_flat[27*8 +: 8];
    wire signed [8-1:0] A_4_0 = a_flat[28*8 +: 8], A_4_1 = a_flat[29*8 +: 8], A_4_2 = a_flat[30*8 +: 8], A_4_3 = a_flat[31*8 +: 8], A_4_4 = a_flat[32*8 +: 8], A_4_5 = a_flat[33*8 +: 8], A_4_6 = a_flat[34*8 +: 8];
    wire signed [8-1:0] A_5_0 = a_flat[35*8 +: 8], A_5_1 = a_flat[36*8 +: 8], A_5_2 = a_flat[37*8 +: 8], A_5_3 = a_flat[38*8 +: 8], A_5_4 = a_flat[39*8 +: 8], A_5_5 = a_flat[40*8 +: 8], A_5_6 = a_flat[41*8 +: 8];
    wire signed [8-1:0] A_6_0 = a_flat[42*8 +: 8], A_6_1 = a_flat[43*8 +: 8], A_6_2 = a_flat[44*8 +: 8], A_6_3 = a_flat[45*8 +: 8], A_6_4 = a_flat[46*8 +: 8], A_6_5 = a_flat[47*8 +: 8], A_6_6 = a_flat[48*8 +: 8];
    wire signed [8-1:0] B_0_0 = b_flat[0*8 +: 8], B_0_1 = b_flat[1*8 +: 8], B_0_2 = b_flat[2*8 +: 8], B_0_3 = b_flat[3*8 +: 8], B_0_4 = b_flat[4*8 +: 8], B_0_5 = b_flat[5*8 +: 8], B_0_6 = b_flat[6*8 +: 8];
    wire signed [8-1:0] B_1_0 = b_flat[7*8 +: 8], B_1_1 = b_flat[8*8 +: 8], B_1_2 = b_flat[9*8 +: 8], B_1_3 = b_flat[10*8 +: 8], B_1_4 = b_flat[11*8 +: 8], B_1_5 = b_flat[12*8 +: 8], B_1_6 = b_flat[13*8 +: 8];
    wire signed [8-1:0] B_2_0 = b_flat[14*8 +: 8], B_2_1 = b_flat[15*8 +: 8], B_2_2 = b_flat[16*8 +: 8], B_2_3 = b_flat[17*8 +: 8], B_2_4 = b_flat[18*8 +: 8], B_2_5 = b_flat[19*8 +: 8], B_2_6 = b_flat[20*8 +: 8];
    wire signed [8-1:0] B_3_0 = b_flat[21*8 +: 8], B_3_1 = b_flat[22*8 +: 8], B_3_2 = b_flat[23*8 +: 8], B_3_3 = b_flat[24*8 +: 8], B_3_4 = b_flat[25*8 +: 8], B_3_5 = b_flat[26*8 +: 8], B_3_6 = b_flat[27*8 +: 8];
    wire signed [8-1:0] B_4_0 = b_flat[28*8 +: 8], B_4_1 = b_flat[29*8 +: 8], B_4_2 = b_flat[30*8 +: 8], B_4_3 = b_flat[31*8 +: 8], B_4_4 = b_flat[32*8 +: 8], B_4_5 = b_flat[33*8 +: 8], B_4_6 = b_flat[34*8 +: 8];
    wire signed [8-1:0] B_5_0 = b_flat[35*8 +: 8], B_5_1 = b_flat[36*8 +: 8], B_5_2 = b_flat[37*8 +: 8], B_5_3 = b_flat[38*8 +: 8], B_5_4 = b_flat[39*8 +: 8], B_5_5 = b_flat[40*8 +: 8], B_5_6 = b_flat[41*8 +: 8];
    wire signed [8-1:0] B_6_0 = b_flat[42*8 +: 8], B_6_1 = b_flat[43*8 +: 8], B_6_2 = b_flat[44*8 +: 8], B_6_3 = b_flat[45*8 +: 8], B_6_4 = b_flat[46*8 +: 8], B_6_5 = b_flat[47*8 +: 8], B_6_6 = b_flat[48*8 +: 8];
    wire signed [19-1:0] C_0_0 = c_flat[0*19 +: 19], C_0_1 = c_flat[1*19 +: 19], C_0_2 = c_flat[2*19 +: 19], C_0_3 = c_flat[3*19 +: 19], C_0_4 = c_flat[4*19 +: 19], C_0_5 = c_flat[5*19 +: 19], C_0_6 = c_flat[6*19 +: 19];
    wire signed [19-1:0] C_1_0 = c_flat[7*19 +: 19], C_1_1 = c_flat[8*19 +: 19], C_1_2 = c_flat[9*19 +: 19], C_1_3 = c_flat[10*19 +: 19], C_1_4 = c_flat[11*19 +: 19], C_1_5 = c_flat[12*19 +: 19], C_1_6 = c_flat[13*19 +: 19];
    wire signed [19-1:0] C_2_0 = c_flat[14*19 +: 19], C_2_1 = c_flat[15*19 +: 19], C_2_2 = c_flat[16*19 +: 19], C_2_3 = c_flat[17*19 +: 19], C_2_4 = c_flat[18*19 +: 19], C_2_5 = c_flat[19*19 +: 19], C_2_6 = c_flat[20*19 +: 19];
    wire signed [19-1:0] C_3_0 = c_flat[21*19 +: 19], C_3_1 = c_flat[22*19 +: 19], C_3_2 = c_flat[23*19 +: 19], C_3_3 = c_flat[24*19 +: 19], C_3_4 = c_flat[25*19 +: 19], C_3_5 = c_flat[26*19 +: 19], C_3_6 = c_flat[27*19 +: 19];
    wire signed [19-1:0] C_4_0 = c_flat[28*19 +: 19], C_4_1 = c_flat[29*19 +: 19], C_4_2 = c_flat[30*19 +: 19], C_4_3 = c_flat[31*19 +: 19], C_4_4 = c_flat[32*19 +: 19], C_4_5 = c_flat[33*19 +: 19], C_4_6 = c_flat[34*19 +: 19];
    wire signed [19-1:0] C_5_0 = c_flat[35*19 +: 19], C_5_1 = c_flat[36*19 +: 19], C_5_2 = c_flat[37*19 +: 19], C_5_3 = c_flat[38*19 +: 19], C_5_4 = c_flat[39*19 +: 19], C_5_5 = c_flat[40*19 +: 19], C_5_6 = c_flat[41*19 +: 19];
    wire signed [19-1:0] C_6_0 = c_flat[42*19 +: 19], C_6_1 = c_flat[43*19 +: 19], C_6_2 = c_flat[44*19 +: 19], C_6_3 = c_flat[45*19 +: 19], C_6_4 = c_flat[46*19 +: 19], C_6_5 = c_flat[47*19 +: 19], C_6_6 = c_flat[48*19 +: 19];

    initial begin
        $dumpfile("build/simple_matmul.vcd");
        $dumpvars(0, tb_simple_matmul);    // the whole design
        for (i = 0; i < 7; i = i + 1)
            for (j = 0; j < 7; j = j + 1) begin A[i][j] = 0; B[i][j] = 0; end

        // ===================== CHANGE THESE =====================
        N = 3;                                  // 3, 5 or 7

        A[0][0] =  1;  A[0][1] =  2;  A[0][2] =  3;
        A[1][0] =  4;  A[1][1] =  5;  A[1][2] =  6;
        A[2][0] =  7;  A[2][1] =  8;  A[2][2] =  9;

        B[0][0] =  2;  B[0][1] =  0;  B[0][2] = -1;
        B[1][0] =  0;  B[1][1] =  2;  B[1][2] =  0;
        B[2][0] = -1;  B[2][1] =  0;  B[2][2] =  2;
        // (for 5x5 or 7x7 add rows/columns up to A[N-1][N-1] and B[N-1][N-1])
        // ========================================================

        // pack the matrices: element (i,j) at bits (i*7+j)*8
        for (i = 0; i < 7; i = i + 1)
            for (j = 0; j < 7; j = j + 1) begin
                a_flat[(i*7+j)*8 +: 8] = A[i][j];
                b_flat[(i*7+j)*8 +: 8] = B[i][j];
            end
        size_sel = (N == 3) ? 0 : (N == 5) ? 1 : 2;

        #20 rst_n = 1;
        @(negedge clk) in_valid = 1;            // one clock of in_valid starts it
        @(negedge clk) in_valid = 0;
        cycles = 1;
        while (!out_valid) begin @(negedge clk); cycles = cycles + 1; end

        // print A, B and C, and check C against a plain triple loop
        errors = 0;
        $display("%0dx%0d product, result after %0d cycles", N, N, cycles);
        for (i = 0; i < N; i = i + 1) begin
            $write("  A:");  for (j = 0; j < N; j = j + 1) $write(" %4d", A[i][j]);
            $write("   B:"); for (j = 0; j < N; j = j + 1) $write(" %4d", B[i][j]);
            $write("   C:");
            for (j = 0; j < N; j = j + 1) begin
                sum = 0;
                for (k = 0; k < N; k = k + 1) sum = sum + A[i][k] * B[k][j];
                got = $signed(c_flat[(i*7+j)*19 +: 19]);
                if (got != sum) errors = errors + 1;
                $write(" %6d", got);
            end
            $write("\n");
        end
        $display("  %s", errors == 0 ? "[ok] every element matches" : "[WRONG] some elements differ");
        #50 $finish;
    end
endmodule

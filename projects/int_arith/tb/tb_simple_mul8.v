`timescale 1ns/1ps
// 8-bit multiplier.
// Run:  make demo TEST=simple_mul8               (design picked by ARCH below)
//       make demo TEST=simple_mul8 ARCH=small    (or ARCH=fast, without editing)
// Change the numbers in the "CHANGE THESE" block at the bottom.
module tb_simple_mul8;
    parameter ARCH = 1;                   // 1 = fast (Booth + Wallace tree)   0 = small (shift-add)
    localparam W = 8;                     // operand width
    localparam [2:0] SEL = 0;               // width_sel: 0=8 1=16 2=32 3=64 4=128

    reg clk = 0;
    always #5 clk = ~clk;                 // 10 ns clock

    reg          rst_n = 0, start = 0, is_signed = 0;
    reg  [W-1:0] a = 0, b = 0;            // the operands

    wire [127:0] a_in = a, b_in = b;      // the core takes 128-bit inputs
    wire         busy, done;
    wire [255:0] out;

    mul_top #(.ARCH(ARCH)) dut (.clk(clk), .rst_n(rst_n), .start(start), .width_sel(SEL),
                                .is_signed(is_signed), .a(a_in), .b(b_in),
                                .busy(busy), .done(done), .product(out));

    wire [2*W-1:0] product = out[2*W-1:0];    // the product is 2W bits wide

    integer errors = 0;

    task multiply(input sgn, input [W-1:0] x, input [W-1:0] y);
        integer cycles;
        reg [2*W-1:0] expected;
        begin
            // start, then wait for done, counting clock cycles
            @(negedge clk) is_signed = sgn; a = x; b = y; start = 1;
            cycles = 0;
            while (!done || cycles == 0) begin
                @(negedge clk) start = 0;
                cycles = cycles + 1;
            end
            // the right answer, from Verilog's own '*'
            if (sgn) expected = $signed(x) * $signed(y);
            else     expected = x * y;

            if (sgn) $display("signed:   %0d x %0d = %0d", $signed(x), $signed(y), $signed(product));
            else     $display("unsigned: %0d x %0d = %0d", x, y, product);
            $display("    %0d cycles  %0s", cycles, product === expected ? "[ok]" : "[WRONG]");
            if (product !== expected) errors = errors + 1;
        end
    endtask

    initial begin
        $dumpfile("build/simple_mul8.vcd");
        $dumpvars(0, tb_simple_mul8);   // the whole design
        $display("===== 8-bit multiplier, %0s =====",
                 ARCH ? "fast (Booth radix-4 + Wallace + Kogge-Stone)" : "small (shift-add)");
        #20 rst_n = 1;

        // ================= CHANGE THESE =================
        //  multiply(signed, a, b);
        multiply(0,  200, 15);
        multiply(0,  255, 255);    // largest unsigned
        multiply(1,   -7, 9);
        multiply(1, -128, -128);   // most negative x most negative
        multiply(1,  127, -1);
        multiply(0,    0, 99);     // zero
        // ================================================

        if (errors == 0) $display("ALL CORRECT");
        else             $display("%0d WRONG", errors);
        #50 $finish;
    end
endmodule

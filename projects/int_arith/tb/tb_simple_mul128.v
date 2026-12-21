`timescale 1ns/1ps
// 128-bit multiplier.
// Run:  make demo TEST=simple_mul128               (design picked by ARCH below)
//       make demo TEST=simple_mul128 ARCH=small    (or ARCH=fast, without editing)
// Change the numbers in the "CHANGE THESE" block at the bottom.
module tb_simple_mul128;
    parameter ARCH = 1;                   // 1 = fast (Booth + Wallace tree)   0 = small (shift-add)
    localparam W = 128;                     // operand width
    localparam [2:0] SEL = 4;               // width_sel: 0=8 1=16 2=32 3=64 4=128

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
        $dumpfile("build/simple_mul128.vcd");
        $dumpvars(0, tb_simple_mul128);   // the whole design
        $display("===== 128-bit multiplier, %0s =====",
                 ARCH ? "fast (Booth radix-4 + Wallace + Kogge-Stone)" : "small (shift-add)");
        #20 rst_n = 1;

        // ================= CHANGE THESE =================
        //  multiply(signed, a, b);
        multiply(0,                    128'd12345678901234567890, 128'd98765432109876543210);
        multiply(0, 128'hFFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF, 128'hFFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF);   // largest unsigned
        multiply(1,                   -128'd12345678901234567890, 128'd98765432109876543210);
        multiply(1, 128'h8000_0000_0000_0000_0000_0000_0000_0000, 128'h8000_0000_0000_0000_0000_0000_0000_0000);   // most negative x most negative
        multiply(1,                                           -3, 7);
        // ================================================

        if (errors == 0) $display("ALL CORRECT");
        else             $display("%0d WRONG", errors);
        #50 $finish;
    end
endmodule

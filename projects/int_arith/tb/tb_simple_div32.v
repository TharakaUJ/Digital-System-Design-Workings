`timescale 1ns/1ps
// 32-bit divider.
// Run:  make demo TEST=simple_div32               (design picked by ARCH below)
//       make demo TEST=simple_div32 ARCH=small    (or ARCH=fast, without editing)
// Change the numbers in the "CHANGE THESE" block at the bottom.
module tb_simple_div32;
    parameter ARCH = 1;                   // 1 = fast (radix-4)   0 = small (restoring radix-2)
    localparam W = 32;                     // operand width
    localparam [2:0] SEL = 2;               // width_sel: 0=8 1=16 2=32 3=64 4=128

    reg clk = 0;
    always #5 clk = ~clk;                 // 10 ns clock

    reg          rst_n = 0, start = 0, is_signed = 0;
    reg  [W-1:0] dividend = 0, divisor = 1;

    wire [127:0] n_in = dividend, d_in = divisor;   // the core takes 128-bit inputs
    wire         busy, done, div_by_zero;
    wire [127:0] q_out, r_out;

    div_top #(.ARCH(ARCH)) dut (.clk(clk), .rst_n(rst_n), .start(start), .width_sel(SEL),
                                .is_signed(is_signed), .dividend(n_in), .divisor(d_in),
                                .busy(busy), .done(done), .quotient(q_out),
                                .remainder(r_out), .div_by_zero(div_by_zero));

    wire [W-1:0] quotient = q_out[W-1:0], remainder = r_out[W-1:0];

    integer errors = 0;

    task divide(input sgn, input [W-1:0] x, input [W-1:0] y);
        integer cycles;
        reg [W-1:0] q_exp, r_exp;
        reg ok;
        begin
            // start, then wait for done, counting clock cycles
            @(negedge clk) is_signed = sgn; dividend = x; divisor = y; start = 1;
            cycles = 0;
            while (!done || cycles == 0) begin
                @(negedge clk) start = 0;
                cycles = cycles + 1;
            end

            if (sgn) $display("signed:   %0d / %0d = %0d  remainder %0d",
                              $signed(x), $signed(y), $signed(quotient), $signed(remainder));
            else     $display("unsigned: %0d / %0d = %0d  remainder %0d", x, y, quotient, remainder);

            if (y == 0) begin
                // divide by zero: only the flag is checked
                $display("    divide by zero, div_by_zero flag = %0d", div_by_zero);
                ok = div_by_zero;
            end else begin
                // the right answer, from Verilog's own '/' and '%'
                if (sgn) begin q_exp = $signed(x) / $signed(y); r_exp = $signed(x) % $signed(y); end
                else     begin q_exp = x / y;                   r_exp = x % y;                   end
                ok = (quotient === q_exp) && (remainder === r_exp);
            end
            $display("    %0d cycles  %0s", cycles, ok ? "[ok]" : "[WRONG]");
            if (!ok) errors = errors + 1;
        end
    endtask

    initial begin
        $dumpfile("build/simple_div32.vcd");
        $dumpvars(0, tb_simple_div32);   // the whole design
        $display("===== 32-bit divider, %0s =====",
                 ARCH ? "fast (radix-4)" : "small (restoring radix-2)");
        #20 rst_n = 1;

        // ================= CHANGE THESE =================
        //  divide(signed, dividend, divisor);
        divide(0, 32'd4000000000, 65537);
        divide(1,    -2000000000, 7);
        divide(1,      123456789, -1000);
        divide(0,              7, 9);       // smaller than divisor
        divide(0,          12345, 0);       // divide by zero
        // ================================================

        if (errors == 0) $display("ALL CORRECT");
        else             $display("%0d WRONG", errors);
        #50 $finish;
    end
endmodule

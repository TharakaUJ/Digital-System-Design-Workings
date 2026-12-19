`timescale 1ns / 1ps
module tb___NAME__;
    localparam int W = 8;
    logic clk = 0, rst = 1;
    logic [W-1:0] a, b;
    logic [W:0]   sum;
    int errors = 0;

    __NAME__ #(.W(W)) dut (.*);

    always #5 clk = ~clk;

    initial begin
        $dumpfile("build/__NAME__.vcd");
        $dumpvars(0, tb___NAME__);
        a = 0; b = 0;
        repeat (2) @(posedge clk);
        rst = 0;
        repeat (100) begin
            a = $urandom; b = $urandom;
            @(posedge clk); #1;
            if (sum !== a + b) begin
                errors++;
                $display("ERROR: %0d + %0d = %0d, got %0d", a, b, a + b, sum);
            end
        end
        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule

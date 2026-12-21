`timescale 1ns/1ps
// Board top fpga_arith_top with the JTAG link, simulated.
//   (no plusargs)  self-check: a few operations through the whole JTAG path
//   +stdin         serve the CLI (scripts/fpga_cli.py --sim): reads lines
//                  "W <len> <hex>" (write command) / "R <len>" (read response)
//                  from stdin and answers "OK" / "D <hex>"
module tb_fpga_arith;
    localparam L = 304;
    reg CLOCK_50 = 0;
    always #10 CLOCK_50 = ~CLOCK_50;
    reg  [3:0]  KEY = 4'b1110;
    wire [17:0] LEDR; wire [8:0] LEDG;
    wire [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7;

    fpga_arith_top dut (CLOCK_50, KEY, LEDR, LEDG, HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7);

    reg [4095:0] din, dout;
    integer      errors = 0;

    // one operation the way the CLI does it: write, then read until the tag matches
    task op; input is_div, fast, sgn; input [2:0] wsel; input [127:0] a, b; input [7:0] tag;
             output [255:0] res; output [15:0] cyc; output dz;
        integer k;
        begin
            din = 0;
            din[127:0] = b; din[255:128] = a; din[258:256] = wsel;
            din[259] = sgn; din[260] = fast; din[261] = is_div; din[271:264] = tag;
            dut.link.vj.dr_shift(2'd1, L, din, dout);
            k = 0;
            dout = 0;
            while (dout[287:280] !== tag && k < 20) begin
                dut.link.vj.dr_shift(2'd2, L, 0, dout); k = k + 1;
            end
            if (dout[303:288] !== 16'hA417) begin
                $display("FAIL: bad ID %h", dout[303:288]); errors = errors + 1;
            end
            res = dout[255:0]; cyc = dout[271:256]; dz = dout[272];
        end
    endtask

    task check; input [8*24-1:0] what; input [255:0] got, exp; input [15:0] cyc, exp_cyc;
        begin
            if (got !== exp || cyc !== exp_cyc) begin
                errors = errors + 1;
                $display("FAIL %0s: got %0d (%0d cycles), expected %0d (%0d cycles)",
                         what, got, cyc, exp, exp_cyc);
            end else
                $display("ok   %0s = %0d in %0d cycles", what, got, cyc);
        end
    endtask

    reg [8*1300-1:0] line;
    integer n, r;
    reg [255:0] res; reg [15:0] cyc; reg dz;
    initial begin
        #200 KEY[0] = 1'b1;
        #400;
        if ($test$plusargs("stdin")) begin
            $display("READY sim fpga_arith_top");
            $fflush();
            r = 1;
            while (r > 0) begin
                r = $fgets(line, 32'h8000_0000);
                if (r > 0) begin
                    din = 0;
                    if ($sscanf(line, "W %d %h", n, din) == 2) begin
                        dut.link.vj.dr_shift(2'd1, n, din, dout); $display("OK");
                    end else if ($sscanf(line, "R %d", n) == 1) begin
                        dut.link.vj.dr_shift(2'd2, n, 0, dout); $display("D %0h", dout);
                    end else if (line[7:0] == "Q" || line[15:8] == "Q")
                        r = 0;
                    else
                        $display("ERR bad command");
                    $fflush();
                end
            end
            $finish;
        end

        op(0, 1, 0, 3'd0, 200, 15, 8'd1, res, cyc, dz);
        check("mul fast 8u 200*15", res, 3000, cyc, 2);
        op(0, 0, 1, 3'd1, -300, 250, 8'd2, res, cyc, dz);
        check("mul small 16s -300*250", res, -256'sd75000, cyc, 18);
        op(1, 1, 0, 3'd2, 4000000000, 65537, 8'd3, res, cyc, dz);
        check("div fast 32u quotient", res[255:128], 61034, cyc, 17);
        check("div fast 32u remainder", res[127:0], 14742, cyc, 17);
        op(1, 0, 1, 3'd0, -100, 7, 8'd4, res, cyc, dz);
        check("div small 8s quotient", res[255:128], {128{1'b1}} - 13, cyc, 9);
        op(0, 1, 0, 3'd4, {128{1'b1}}, {128{1'b1}}, 8'd5, res, cyc, dz);
        check("mul fast 128u max*max", res, {{127{1'b1}}, 1'b0, {127{1'b0}}, 1'b1}, cyc, 2);
        $display("----\nFPGA_ARITH (JTAG link): %0d errors  => %s", errors, errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

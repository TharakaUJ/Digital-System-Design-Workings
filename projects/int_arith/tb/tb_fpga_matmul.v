`timescale 1ns/1ps
// Board top fpga_matmul_top with the JTAG link, simulated.
//   (no plusargs)  self-check: one 3x3 and one 7x7 product through the JTAG path
//   +stdin         serve the CLI (scripts/fpga_cli.py --sim), see tb_fpga_arith.v
module tb_fpga_matmul;
    localparam L = 980, DW = 8, AW = 2*DW + 3;
    reg CLOCK_50 = 0;
    always #10 CLOCK_50 = ~CLOCK_50;
    reg  [3:0]  KEY = 4'b1110;
    wire [17:0] LEDR; wire [8:0] LEDG;
    wire [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7;

    fpga_matmul_top dut (CLOCK_50, KEY, LEDR, LEDG, HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7);

    reg [4095:0] din, dout;
    integer      errors = 0;
    reg signed [DW-1:0] ma [0:48], mb [0:48];

    task trial; input integer n; input [7:0] tag;
        integer i, j, k, t, bad;
        reg signed [AW-1:0] acc, got;
        begin
            din = 0;
            for (i = 0; i < 49; i = i + 1) begin
                ma[i] = 0; mb[i] = 0;
                if (i / 7 < n && i % 7 < n) begin ma[i] = $urandom; mb[i] = $urandom; end
                din[392 + i*DW +: DW] = ma[i];
                din[i*DW +: DW]       = mb[i];
            end
            din[785:784] = (n == 3) ? 0 : (n == 5) ? 1 : 2;
            din[799:792] = tag;
            dut.link.vj.dr_shift(2'd1, L, din, dout);
            t = 0; dout = 0;
            while (dout[963:956] !== tag && t < 20) begin
                dut.link.vj.dr_shift(2'd2, L, 0, dout); t = t + 1;
            end
            bad = 0;
            for (i = 0; i < 7; i = i + 1)
                for (j = 0; j < 7; j = j + 1) begin
                    acc = 0;
                    if (i < n && j < n)
                        for (k = 0; k < n; k = k + 1) acc = acc + ma[i*7+k] * mb[k*7+j];
                    got = dout[(i*7+j)*AW +: AW];
                    if (got !== acc) bad = bad + 1;
                end
            if (bad || dout[947:932] !== 3 || dout[979:964] !== 16'h3A7B) begin
                errors = errors + 1;
                $display("FAIL %0dx%0d: %0d wrong elements, %0d cycles, ID %h",
                         n, n, bad, dout[947:932], dout[979:964]);
            end else
                $display("ok   %0dx%0d product in %0d cycles", n, n, dout[947:932]);
        end
    endtask

    reg [8*1300-1:0] line;
    integer n, r;
    initial begin
        #200 KEY[0] = 1'b1;
        #400;
        if ($test$plusargs("stdin")) begin
            $display("READY sim fpga_matmul_top");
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

        trial(3, 8'd1);
        trial(5, 8'd2);
        trial(7, 8'd3);
        $display("----\nFPGA_MATMUL (JTAG link): %0d errors  => %s", errors, errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule

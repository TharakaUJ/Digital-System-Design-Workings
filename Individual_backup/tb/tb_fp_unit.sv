`timescale 1ns/1ps

// Self-checking testbench. Run with +vectors=<file> (see scripts/gen_vectors.py).
// 1. directed protocol checks: latency, busy/valid, start-while-busy,
//    back-to-back start, reset mid-operation
// 2. every vector in the file, with the inputs scrambled while the unit is busy
module tb_fp_unit;
    parameter int DIV_STEPS = 2;
    localparam int TIMEOUT  = 200;
    localparam int DIV_LAT  = 2 + (26 + DIV_STEPS - 1) / DIV_STEPS;

    logic        clk = 0, rst = 1, start = 0;
    logic [1:0]  operation = 0, rnd_mode = 0;
    logic [31:0] a = 0, b = 0, result;
    logic [4:0]  flags;
    logic        valid, busy;

    fp_unit_top #(.DIV_STEPS(DIV_STEPS)) dut (.*);

    always #5 clk = ~clk;

    int errors = 0, checked = 0;
    int lat_min[4], lat_max[4];

    task automatic fail(input string msg);
        errors++;
        if (errors <= 20) $display("FAIL: %s", msg);
    endtask

    // Issue one op: start at a negedge, then scramble every input while busy.
    // lat = cycles from the start cycle to the valid cycle.
    task automatic do_op(input [1:0] op, input [1:0] rm, input [31:0] x, input [31:0] y,
                         output [31:0] res, output [4:0] fl, output int lat);
        @(negedge clk);
        if (valid) fail("valid high for more than one cycle");
        operation = op; rnd_mode = rm; a = x; b = y; start = 1;
        @(negedge clk);
        start = 0;
        lat = 1;
        while (!valid && lat < TIMEOUT) begin
            if (!busy) fail("busy low while operation in flight");
            {a, b} = {$urandom, $urandom};
            operation = $urandom; rnd_mode = $urandom; start = $urandom;
            @(negedge clk);
            lat++;
        end
        start = 0;
        if (!valid) fail("timeout waiting for valid");
        if (busy)   fail("busy still high when valid");
        res = result; fl = flags;
    endtask

    task automatic expect_op(input [1:0] op, input [1:0] rm, input [31:0] x, input [31:0] y,
                             input [31:0] exp_res, input [4:0] exp_fl, input int exp_lat);
        logic [31:0] res; logic [4:0] fl; int lat;
        do_op(op, rm, x, y, res, fl, lat);
        if (res !== exp_res || fl !== exp_fl)
            fail($sformatf("op=%0d rm=%0d a=%h b=%h got %h/%h exp %h/%h",
                           op, rm, x, y, res, fl, exp_res, exp_fl));
        if (exp_lat >= 0 && lat != exp_lat)
            fail($sformatf("op=%0d latency %0d, expected %0d", op, lat, exp_lat));
    endtask

    // ---- directed checks ---------------------------------------------------
    task automatic directed();
        logic [31:0] res; logic [4:0] fl; int lat;

        // latency on ordinary operands: 1.5 op 2.5; specials answer in 1 cycle
        expect_op(0, 0, 32'h3FC00000, 32'h40200000, 32'h40800000, 5'h00, 4);
        expect_op(1, 0, 32'h3FC00000, 32'h40200000, 32'hBF800000, 5'h00, 4);
        expect_op(2, 0, 32'h3FC00000, 32'h40200000, 32'h40700000, 5'h00, 3);
        expect_op(3, 0, 32'h3FC00000, 32'h40200000, 32'h3F19999A, 5'h01, DIV_LAT);
        expect_op(3, 0, 32'h3F800000, 32'h00000000, 32'h7F800000, 5'h08, 1);
        expect_op(0, 0, 32'h7FC00000, 32'h3F800000, 32'h7FC00000, 5'h00, 1);

        // busy/valid shape on a division
        @(negedge clk);
        operation = 3; a = 32'h3F800000; b = 32'h40400000; start = 1;
        if (busy || valid) fail("busy/valid not idle before start");
        @(negedge clk);
        start = 0;
        if (!busy) fail("busy not set after start");

        // second start while busy must be ignored; a changes must not matter
        a = 32'h40000000; operation = 2; start = 1;
        @(negedge clk);
        start = 0;
        while (!valid) @(negedge clk);
        if (result !== 32'h3EAAAAAB) fail($sformatf("ignored-start case: got %h", result));

        // back-to-back: start in the valid cycle of the previous op
        a = 32'h3F800000; b = 32'h3F800000; operation = 0; start = 1;
        @(negedge clk);
        start = 0;
        while (!valid) @(negedge clk);
        a = 32'h40000000; b = 32'h40400000; operation = 2; start = 1;
        @(negedge clk);
        start = 0;
        while (!valid) @(negedge clk);
        if (result !== 32'h40C00000) fail($sformatf("back-to-back: got %h", result));

        // result and flags hold until the next result
        repeat (5) @(negedge clk);
        if (result !== 32'h40C00000) fail("result not held");

        // reset in the middle of a division
        operation = 3; a = 32'h3F800000; b = 32'h40400000; start = 1;
        @(negedge clk);
        start = 0;
        repeat (3) @(negedge clk);
        rst = 1;
        @(negedge clk);
        rst = 0;
        if (busy || valid) fail("busy/valid after reset");
        repeat (DIV_LAT + 2) begin
            @(negedge clk);
            if (valid) fail("stale valid after reset");
        end
        expect_op(0, 0, 32'h3F800000, 32'h3F800000, 32'h40000000, 5'h00, 4);
    endtask

    // ---- vector file -------------------------------------------------------
    task automatic run_vectors(input string fname);
        int fd, n, op, rm, lat;
        logic [31:0] x, y, exp_res, res;
        logic [7:0]  exp_fl;
        logic [4:0]  fl;

        fd = $fopen(fname, "r");
        if (fd == 0) begin
            $display("cannot open %s", fname);
            $finish;
        end
        while (!$feof(fd)) begin
            n = $fscanf(fd, "%d %d %h %h %h %h\n", op, rm, x, y, exp_res, exp_fl);
            if (n == 6) begin
                do_op(op[1:0], rm[1:0], x, y, res, fl, lat);
                checked++;
                lat_min[op] = lat < lat_min[op] ? lat : lat_min[op];
                lat_max[op] = lat > lat_max[op] ? lat : lat_max[op];
                if (res !== exp_res || fl !== exp_fl[4:0])
                    fail($sformatf("op=%0d rm=%0d a=%h b=%h got %h/%h exp %h/%h",
                                   op, rm, x, y, res, fl, exp_res, exp_fl[4:0]));
            end
        end
        $fclose(fd);
    endtask

    string vec_file;
    initial begin
        for (int i = 0; i < 4; i++) begin
            lat_min[i] = 1000;
            lat_max[i] = 0;
        end
        repeat (3) @(negedge clk);
        rst = 0;

        directed();
        if ($value$plusargs("vectors=%s", vec_file)) run_vectors(vec_file);

        $display("DIV_STEPS=%0d  vectors checked: %0d", DIV_STEPS, checked);
        if (checked > 0) begin
            $display("latency (min..max cycles)  ADD %0d..%0d  SUB %0d..%0d  MUL %0d..%0d  DIV %0d..%0d",
                     lat_min[0], lat_max[0], lat_min[1], lat_max[1],
                     lat_min[2], lat_max[2], lat_min[3], lat_max[3]);
        end
        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule

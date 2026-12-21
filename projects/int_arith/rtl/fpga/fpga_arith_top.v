//============================================================================
// fpga_arith_top.v : DE2-115 top, multiplier + divider driven over JTAG
//
// Holds all four cores (mul / div, fast / small) so both architectures can be
// compared on the chip. System clock = CLOCK_50 / 2 = 25 MHz (the fast
// multiplier closes at ~42 MHz). The clock is halved by a flip-flop, no PLL.
//
// Command frame (304 bits, from the PC)       Response frame (304 bits, to the PC)
//   [127:0]   b                                 [255:0]   mul: product
//   [255:128] a                                           div: {quotient, remainder}
//   [258:256] width_sel (0:8 .. 4:128)          [271:256] cycles, start -> done
//   [259]     signed                            [272]     div_by_zero
//   [260]     arch: 1 fast, 0 small             [273]     busy
//   [261]     op:   0 mul,  1 div               [274]     arch   [275] op of the result
//   [271:264] tag                               [287:280] tag of the result
//                                               [303:288] ID = 16'hA417
//
// Board: KEY0 = reset. HEX7..4 = low 16 bits of the result (hex),
// HEX3..0 = cycle count (decimal), LEDR = low 18 bits of the result,
// LEDG0 heartbeat, LEDG1 busy, LEDG2 fast, LEDG3 div, LEDG4 div by zero,
// LEDG8 toggles on every command from the PC.
//============================================================================
module fpga_arith_top (
    input         CLOCK_50,
    input  [3:0]  KEY,
    output [17:0] LEDR,
    output [8:0]  LEDG,
    output [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7
);
    localparam L = 304;

    // ---------------- clock and reset
    reg clk_div = 1'b0;
    always @(posedge CLOCK_50) clk_div <= ~clk_div;
    wire clk = clk_div;

    reg [2:0] rst_sync = 3'b000;
    always @(posedge clk) rst_sync <= {rst_sync[1:0], KEY[0]};
    wire rst_n = rst_sync[2];

    // ---------------- PC link
    wire [L-1:0] cmd;
    wire         cmd_valid, activity;
    reg  [L-1:0] resp;
    jtag_link #(.L(L)) link (.clk(clk), .rst_n(rst_n), .cmd(cmd), .cmd_valid(cmd_valid),
                             .resp(resp), .activity(activity));

    wire [127:0] b      = cmd[127:0];
    wire [127:0] a      = cmd[255:128];
    wire [2:0]   wsel   = cmd[258:256];
    wire         sgn    = cmd[259];
    wire         fast   = cmd[260];
    wire         is_div = cmd[261];
    wire [7:0]   tag    = cmd[271:264];

    // ---------------- the four cores
    reg  go;
    wire st_ms = go & ~is_div & ~fast, st_mf = go & ~is_div & fast;
    wire st_ds = go &  is_div & ~fast, st_df = go &  is_div & fast;
    wire bz_ms, bz_mf, bz_ds, bz_df, dn_ms, dn_mf, dn_ds, dn_df, dz_s, dz_f;
    wire [255:0] p_s, p_f;
    wire [127:0] q_s, r_s, q_f, r_f;

    mul_top #(.ARCH(0)) mul_s (clk, rst_n, st_ms, wsel, sgn, a, b, bz_ms, dn_ms, p_s);
    mul_top #(.ARCH(1)) mul_f (clk, rst_n, st_mf, wsel, sgn, a, b, bz_mf, dn_mf, p_f);
    div_top #(.ARCH(0)) div_s (clk, rst_n, st_ds, wsel, sgn, a, b, bz_ds, dn_ds, q_s, r_s, dz_s);
    div_top #(.ARCH(1)) div_f (clk, rst_n, st_df, wsel, sgn, a, b, bz_df, dn_df, q_f, r_f, dz_f);

    wire         done = is_div ? (fast ? dn_df : dn_ds) : (fast ? dn_mf : dn_ms);
    wire [255:0] res  = is_div ? (fast ? {q_f, r_f} : {q_s, r_s}) : (fast ? p_f : p_s);
    wire         dz   = is_div & (fast ? dz_f : dz_s);

    // ---------------- control and cycle counter
    // cycles = clock edges from the one that samples start to the one that
    // sets done (same count as the simulation testbenches report)
    reg        running;
    reg [15:0] cycles;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            go <= 0; running <= 0; cycles <= 0; resp <= {L{1'b0}};
            resp[303:288] <= 16'hA417;
        end else begin
            go <= cmd_valid & ~running;
            resp[273] <= running | go;
            if (go) begin
                running <= 1'b1; cycles <= 16'd1;
            end else if (running) begin
                if (done) begin
                    running        <= 1'b0;
                    resp[255:0]    <= res;
                    resp[271:256]  <= cycles;
                    resp[272]      <= dz;
                    resp[274]      <= fast;
                    resp[275]      <= is_div;
                    resp[287:280]  <= tag;
                end else
                    cycles <= cycles + 1'b1;
            end
        end
    end

    // ---------------- board display
    wire [19:0] bcd;
    bin2bcd conv (.bin(resp[271:256]), .bcd(bcd));
    hex7seg h0 (bcd[3:0],      HEX0);
    hex7seg h1 (bcd[7:4],      HEX1);
    hex7seg h2 (bcd[11:8],     HEX2);
    hex7seg h3 (bcd[15:12],    HEX3);
    hex7seg h4 (resp[3:0],     HEX4);
    hex7seg h5 (resp[7:4],     HEX5);
    hex7seg h6 (resp[11:8],    HEX6);
    hex7seg h7 (resp[15:12],   HEX7);

    reg [24:0] beat;
    always @(posedge clk) beat <= beat + 1'b1;
    assign LEDR = resp[17:0];
    assign LEDG = {activity, 3'b000, resp[272], resp[275], resp[274], resp[273], beat[24]};
endmodule

//============================================================================
// fpga_matmul_top.v : DE2-115 top, 3x3 / 5x5 / 7x7 matrix multiplier over JTAG
//
// System clock = CLOCK_50 (the matrix multiplier closes at ~85 MHz).
//
// Command frame (980 bits, from the PC)       Response frame (980 bits, to the PC)
//   [391:0]   B (8-bit signed, 7x7 frame)       [930:0]   C (19-bit signed, 7x7 frame)
//   [783:392] A                                 [947:932] cycles, in_valid -> out_valid
//   [785:784] size_sel (0:3x3 1:5x5 2:7x7)      [948]     busy
//   [799:792] tag                               [963:956] tag of the result
//                                               [979:964] ID = 16'h3A7B
// Element (i,j) is at flat[(i*7+j)*W +: W].
//
// Board: KEY0 = reset. HEX7..4 = C[0][0] (hex, low 16 bits),
// HEX3..0 = cycle count (decimal), LEDG0 heartbeat, LEDG1 busy,
// LEDG8 toggles on every command from the PC.
//============================================================================
module fpga_matmul_top (
    input         CLOCK_50,
    input  [3:0]  KEY,
    output [17:0] LEDR,
    output [8:0]  LEDG,
    output [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7
);
    localparam L = 980, DW = 8, AW = 2*DW + 3;

    wire clk = CLOCK_50;
    reg [2:0] rst_sync = 3'b000;
    always @(posedge clk) rst_sync <= {rst_sync[1:0], KEY[0]};
    wire rst_n = rst_sync[2];

    wire [L-1:0] cmd;
    wire         cmd_valid, activity;
    reg  [L-1:0] resp;
    jtag_link #(.L(L)) link (.clk(clk), .rst_n(rst_n), .cmd(cmd), .cmd_valid(cmd_valid),
                             .resp(resp), .activity(activity));

    reg  go;
    wire out_valid;
    wire [49*AW-1:0] c_flat;
    matmul #(.DW(DW)) mm (.clk(clk), .rst_n(rst_n), .in_valid(go), .size_sel(cmd[785:784]),
                          .a_flat(cmd[783:392]), .b_flat(cmd[391:0]),
                          .out_valid(out_valid), .c_flat(c_flat));

    reg        running;
    reg [15:0] cycles;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            go <= 0; running <= 0; cycles <= 0; resp <= {L{1'b0}};
            resp[979:964] <= 16'h3A7B;
        end else begin
            go <= cmd_valid & ~running;
            resp[948] <= running | go;
            if (go) begin
                running <= 1'b1; cycles <= 16'd1;
            end else if (running) begin
                if (out_valid) begin
                    running        <= 1'b0;
                    resp[930:0]    <= c_flat;
                    resp[947:932]  <= cycles;
                    resp[963:956]  <= cmd[799:792];
                end else
                    cycles <= cycles + 1'b1;
            end
        end
    end

    wire [19:0] bcd;
    bin2bcd conv (.bin(resp[947:932]), .bcd(bcd));
    hex7seg h0 (bcd[3:0],    HEX0);
    hex7seg h1 (bcd[7:4],    HEX1);
    hex7seg h2 (bcd[11:8],   HEX2);
    hex7seg h3 (bcd[15:12],  HEX3);
    hex7seg h4 (resp[3:0],   HEX4);
    hex7seg h5 (resp[7:4],   HEX5);
    hex7seg h6 (resp[11:8],  HEX6);
    hex7seg h7 (resp[15:12], HEX7);

    reg [25:0] beat;
    always @(posedge clk) beat <= beat + 1'b1;
    assign LEDR = resp[17:0];
    assign LEDG = {activity, 6'b000000, resp[948], beat[25]};
endmodule

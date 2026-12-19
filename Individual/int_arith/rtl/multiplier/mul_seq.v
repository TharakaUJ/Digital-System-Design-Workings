//============================================================================
// mul_seq.v : LOW-COST multiplier  (sequential shift-and-add, UNSIGNED)
//   One W-bit adder, 1 bit of the multiplier per clock.
//   Run-time width w (8..128): w iterations, then one alignment cycle.
//   Latency = w + 2 cycles from start to done.
//============================================================================
module mul_seq (
    input              clk,
    input              rst_n,
    input              start,
    input      [7:0]   w,            // number of valid bits (8..128)
    input      [127:0] a,
    input      [127:0] b,
    output reg         busy,
    output reg         done,
    output reg [255:0] p
);
    reg [127:0] acc, mpl, a_r;
    reg [7:0]   cnt, shamt;
    reg         align;

    wire [128:0] t = {1'b0, acc} + (mpl[0] ? {1'b0, a_r} : 129'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 0; done <= 0; align <= 0; p <= 0;
            acc <= 0; mpl <= 0; a_r <= 0; cnt <= 0; shamt <= 0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                acc <= 0; mpl <= b; a_r <= a;
                cnt <= w; shamt <= 8'd128 - w;
                busy <= 1'b1; align <= 1'b0;
            end else if (busy && !align) begin
                acc <= t[128:1];
                mpl <= {t[0], mpl[127:1]};
                cnt <= cnt - 1'b1;
                if (cnt == 8'd1) align <= 1'b1;
            end else if (busy && align) begin
                // product currently sits scaled by 2^(128-w) -> realign
                p    <= {acc, mpl} >> shamt;
                busy <= 1'b0; align <= 1'b0; done <= 1'b1;
            end
        end
    end
endmodule

//============================================================================
// board_io.v : DE2-115 display helpers
//   hex7seg : 4-bit value -> 7-segment pattern (active low, segment 0 = top)
//   bin2bcd : 16-bit binary -> 5 BCD digits (double dabble, combinational)
//============================================================================
module hex7seg (
    input      [3:0] x,
    output reg [6:0] seg
);
    always @* case (x)
        4'h0: seg = 7'b1000000;  4'h1: seg = 7'b1111001;
        4'h2: seg = 7'b0100100;  4'h3: seg = 7'b0110000;
        4'h4: seg = 7'b0011001;  4'h5: seg = 7'b0010010;
        4'h6: seg = 7'b0000010;  4'h7: seg = 7'b1111000;
        4'h8: seg = 7'b0000000;  4'h9: seg = 7'b0010000;
        4'hA: seg = 7'b0001000;  4'hB: seg = 7'b0000011;
        4'hC: seg = 7'b1000110;  4'hD: seg = 7'b0100001;
        4'hE: seg = 7'b0000110;  default: seg = 7'b0001110;
    endcase
endmodule

module bin2bcd (
    input      [15:0] bin,
    output reg [19:0] bcd
);
    integer i, d;
    always @* begin
        bcd = 20'd0;
        for (i = 15; i >= 0; i = i - 1) begin
            for (d = 0; d < 5; d = d + 1)
                if (bcd[4*d +: 4] > 4'd4) bcd[4*d +: 4] = bcd[4*d +: 4] + 4'd3;
            bcd = {bcd[18:0], bin[i]};
        end
    end
endmodule

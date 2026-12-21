module width_decode (
    input  [2:0] sel,
    output [7:0] w
);
    assign w = (sel == 3'd0) ? 8'd8  :
               (sel == 3'd1) ? 8'd16 :
               (sel == 3'd2) ? 8'd32 :
               (sel == 3'd3) ? 8'd64 : 8'd128;
endmodule

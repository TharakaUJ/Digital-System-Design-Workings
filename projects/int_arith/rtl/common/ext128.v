module ext128 (
    input  [127:0] x,
    input  [2:0]   sel,
    input          sgn,
    output [127:0] y
);
    assign y = (sel == 3'd0) ? {{120{sgn & x[7]}},  x[7:0]}  :
               (sel == 3'd1) ? {{112{sgn & x[15]}}, x[15:0]} :
               (sel == 3'd2) ? {{96{sgn & x[31]}},  x[31:0]} :
               (sel == 3'd3) ? {{64{sgn & x[63]}},  x[63:0]} : x;
endmodule

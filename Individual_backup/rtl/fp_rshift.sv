// Logical right shift where every bit shifted out is ORed into bit 0 (sticky).
// Shift amounts >= W collapse the input into just the sticky bit.
module fp_rshift #(
    parameter int W = 27
)(
    input  logic [W-1:0] x,
    input  logic [8:0]   sh,
    output logic [W-1:0] y
);
    localparam int SW = $clog2(W + 1);

    logic [SW-1:0] s;
    logic [W-1:0]  shifted, lost_mask;

    assign s         = (sh > 9'(W)) ? SW'(W) : sh[SW-1:0];
    assign shifted   = x >> s;
    assign lost_mask = ~({W{1'b1}} << s);

    assign y = {shifted[W-1:1], shifted[0] | (|(x & lost_mask))};
endmodule

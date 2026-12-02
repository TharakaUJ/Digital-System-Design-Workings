// Decodes the cases that never need the datapath: NaN, infinity, and
// zero operands of mul/div. flags = {NV, DZ, OF, UF, NX}.
// op: 0 ADD, 1 SUB, 2 MUL, 3 DIV. Generated NaNs are the canonical 0x7FC00000;
// an input NaN is propagated (quieted), first operand first.
module fp_special (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [1:0]  op,

    output logic        special,
    output logic [31:0] result,
    output logic [4:0]  flags
);
    logic nv, dz;
    assign flags = {nv, dz, 3'b000};

    localparam logic [31:0] QNAN = 32'h7FC00000;
    localparam logic [30:0] INF  = 31'h7F800000;

    wire a_exp1 = &a[30:23], b_exp1 = &b[30:23];
    wire a_nan  = a_exp1 & (|a[22:0]),  b_nan = b_exp1 & (|b[22:0]);
    wire a_snan = a_nan & ~a[22],       b_snan = b_nan & ~b[22];
    wire a_inf  = a_exp1 & ~(|a[22:0]), b_inf = b_exp1 & ~(|b[22:0]);
    wire a_zero = ~(|a[30:0]),          b_zero = ~(|b[30:0]);

    wire sa  = a[31];
    wire sb  = b[31] ^ (op == 2'd1);          // effective sign of b for add/sub
    wire sx  = a[31] ^ b[31];                 // sign for mul/div
    wire add = ~op[1], is_mul = ~op[0];
    wire [31:0] qa = {a[31], 8'hFF, 1'b1, a[21:0]};      // a, b quieted
    wire [31:0] qb = {b[31], 8'hFF, 1'b1, b[21:0]};

    always_comb begin
        special = 1'b1;
        result  = '0;
        nv      = 1'b0;
        dz      = 1'b0;

        if (a_nan | b_nan) begin
            result = a_nan ? qa : qb;
            nv = a_snan | b_snan;
        end else if (add) begin
            if (a_inf & b_inf & (sa != sb)) begin
                result = QNAN;
                nv = 1'b1;
            end else if (a_inf | b_inf) begin
                result = {a_inf ? sa : sb, INF};
            end else begin
                special = 1'b0;
            end
        end else if (is_mul) begin                              // MUL
            if ((a_inf & b_zero) | (a_zero & b_inf)) begin
                result = QNAN;
                nv = 1'b1;
            end else if (a_inf | b_inf) begin
                result = {sx, INF};
            end else if (a_zero | b_zero) begin
                result = {sx, 31'b0};
            end else begin
                special = 1'b0;
            end
        end else begin                                          // DIV
            if ((a_inf & b_inf) | (a_zero & b_zero)) begin
                result = QNAN;
                nv = 1'b1;
            end else if (a_inf | b_zero) begin
                result = {sx, INF};
                dz = b_zero & ~a_inf;                            // x/0, x finite
            end else if (a_zero | b_inf) begin
                result = {sx, 31'b0};
            end else begin
                special = 1'b0;
            end
        end
    end
endmodule

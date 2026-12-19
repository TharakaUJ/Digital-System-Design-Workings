// Configurable IEEE 754-2008 binary32 add / sub / mul / div unit.
//
//   operation: 0 ADD, 1 SUB, 2 MUL, 3 DIV
//   rnd_mode : 0 RNE, 1 RTZ, 2 RDN (toward -inf), 3 RUP (toward +inf)
//   flags    : {invalid, div-by-zero, overflow, underflow, inexact}
//
// Pulse start for one cycle while busy is low; operands are captured, so a, b,
// operation and rnd_mode may change afterwards. valid pulses for one cycle
// when result/flags are ready (they hold until the next result). A start
// while busy is ignored.
//
// DIV_STEPS (parameter) sets how many quotient bits the divider retires per
// clock: fewer = smaller and faster clock, more = fewer cycles.
module fp_unit_top #(
    parameter int DIV_STEPS = 2
)(
    input  logic        clk,
    input  logic        rst,

    input  logic        start,
    input  logic [1:0]  operation,
    input  logic [1:0]  rnd_mode,

    input  logic [31:0] a,
    input  logic [31:0] b,

    output logic [31:0] result,
    output logic [4:0]  flags,
    output logic        valid,
    output logic        busy
);
    // ---- special cases are answered without the datapath ------------------
    logic        sp;
    logic [31:0] sp_result;
    logic [4:0]  sp_flags;

    fp_special u_special (
        .a(a), .b(b), .op(operation),
        .special(sp), .result(sp_result), .flags(sp_flags)
    );

    wire accept = start & ~busy;
    wire go     = accept & ~sp;

    logic [1:0] op_q, rm_q;
    always_ff @(posedge clk) begin
        if (go) begin
            op_q <= operation;
            rm_q <= rnd_mode;
        end
    end

    // ---- datapaths ----------------------------------------------------------
    logic add_done, mul_done, div_done;
    logic add_s, mul_s, div_s;
    logic signed [10:0] add_e, mul_e, div_e;
    logic [23:0] add_m, mul_m, div_m;
    logic add_g, mul_g, div_g, add_st, mul_st, div_st;

    fp_addsub u_addsub (
        .clk(clk), .rst(rst), .start(go & ~operation[1]),
        .a(a), .b(b), .sub(operation[0]), .rm(rm_q),
        .done(add_done), .sign(add_s), .e(add_e), .m(add_m), .g(add_g), .st(add_st)
    );

    fp_mul u_mul (
        .clk(clk), .rst(rst), .start(go & (operation == 2'd2)),
        .a(a), .b(b),
        .done(mul_done), .sign(mul_s), .e(mul_e), .m(mul_m), .g(mul_g), .st(mul_st)
    );

    fp_div #(.DIV_STEPS(DIV_STEPS)) u_div (
        .clk(clk), .rst(rst), .start(go & (operation == 2'd3)),
        .a(a), .b(b),
        .done(div_done), .sign(div_s), .e(div_e), .m(div_m), .g(div_g), .st(div_st)
    );

    // ---- shared round / pack ------------------------------------------------
    logic        r_sign, r_g, r_st;
    logic signed [10:0] r_e;
    logic [23:0] r_m;

    always_comb begin
        case (op_q)
            2'd2:    {r_sign, r_e, r_m, r_g, r_st} = {mul_s, mul_e, mul_m, mul_g, mul_st};
            2'd3:    {r_sign, r_e, r_m, r_g, r_st} = {div_s, div_e, div_m, div_g, div_st};
            default: {r_sign, r_e, r_m, r_g, r_st} = {add_s, add_e, add_m, add_g, add_st};
        endcase
    end

    logic [31:0] rnd_result;
    logic        rnd_of, rnd_uf, rnd_nx;

    fp_round u_round (
        .sign(r_sign), .e(r_e), .m(r_m), .g(r_g), .st(r_st), .rm(rm_q),
        .result(rnd_result), .overflow(rnd_of), .underflow(rnd_uf), .inexact(rnd_nx)
    );

    // ---- handshake and output registers -------------------------------------
    wire finish = busy & (add_done | mul_done | div_done);

    always_ff @(posedge clk) begin
        if (rst) begin
            busy  <= 1'b0;
            valid <= 1'b0;
        end else begin
            valid <= (accept & sp) | finish;
            if (go)          busy <= 1'b1;
            else if (finish) busy <= 1'b0;
        end
    end

    always_ff @(posedge clk) begin
        if (accept & sp) begin
            result <= sp_result;
            flags  <= sp_flags;
        end else if (finish) begin
            result <= rnd_result;
            flags  <= {2'b00, rnd_of, rnd_uf, rnd_nx};
        end
    end
endmodule

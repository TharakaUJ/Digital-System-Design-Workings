// Multiply datapath. Only sees finite, non-zero operands (fp_special handles
// the rest). Subnormal operands are normalised one bit per cycle in PRE, so
// normal operands pay nothing for them. done is high 3 cycles after start.
module fp_mul (
    input  logic        clk,
    input  logic        rst,
    input  logic        start,
    input  logic [31:0] a,
    input  logic [31:0] b,

    output logic        done,
    output logic        sign,
    output logic signed [10:0] e,
    output logic [23:0] m,
    output logic        g,
    output logic        st
);
    typedef enum logic [1:0] {IDLE, PRE, MUL, DONE} state_t;
    state_t state;

    logic [23:0] ma, mb;
    logic [47:0] p;
    logic signed [10:0] ex;               // biased exponent of ma*mb if p[46] leads

    wire ha = |a[30:23], hb = |b[30:23];
    wire [7:0] ea = ha ? a[30:23] : 8'd1;
    wire [7:0] eb = hb ? b[30:23] : 8'd1;

    always_ff @(posedge clk) begin
        if (rst) state <= IDLE;
        else case (state)
            IDLE:    if (start) state <= (ha & hb) ? MUL : PRE;
            PRE:     if ((ma[23] | ma[22]) & (mb[23] | mb[22])) state <= MUL;
            MUL:     state <= DONE;
            default: state <= IDLE;
        endcase
    end

    always_ff @(posedge clk) begin
        case (state)
            IDLE: begin                           // free-running until start
                ma   <= {ha, a[22:0]};
                mb   <= {hb, b[22:0]};
                ex   <= 11'(ea) + 11'(eb) - 11'sd127;
                sign <= a[31] ^ b[31];
            end
            PRE: begin
                if (!ma[23]) ma <= ma << 1;
                if (!mb[23]) mb <= mb << 1;
                ex <= ex - 11'(!ma[23]) - 11'(!mb[23]);
            end
            MUL:     p <= ma * mb;
            default: ;
        endcase
    end

    // p in [2^46, 2^48): leading one at bit 47 or 46.
    wire top = p[47];
    assign done = (state == DONE);
    assign e    = ex + 11'(top);
    assign m    = top ? p[47:24] : p[46:23];
    assign g    = top ? p[23]    : p[22];
    assign st   = top ? |p[22:0] : |p[21:0];
endmodule

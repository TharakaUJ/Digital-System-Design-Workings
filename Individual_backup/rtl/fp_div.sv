// Divide datapath: restoring radix-2, DIV_STEPS quotient bits per clock.
// Only sees finite, non-zero operands. Subnormal operands are normalised one
// bit per cycle in PRE. Latency = 3 + ceil(26 / DIV_STEPS) cycles.
//
// The quotient Q = floor(ma * 2^(NQ-1) / mb) has its top bit at NQ-1 when
// ma >= mb, else NQ-2. Bits below the 24 + guard bits, plus a non-zero
// remainder, fold into sticky.
module fp_div #(
    parameter int DIV_STEPS = 2
)(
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
    localparam int NQ  = ((26 + DIV_STEPS - 1) / DIV_STEPS) * DIV_STEPS;
    localparam int CYC = NQ / DIV_STEPS;

    typedef enum logic [1:0] {IDLE, PRE, RUN, DONE} state_t;
    state_t state;

    logic [24:0]   r;                     // remainder, dividend before RUN
    logic [23:0]   mb;
    logic [NQ-1:0] q;
    logic signed [10:0] ex;               // biased exponent if ma >= mb
    localparam int CW = $clog2(CYC + 1);
    logic [CW-1:0] cnt;

    wire ha = |a[30:23], hb = |b[30:23];
    wire [7:0] ea = ha ? a[30:23] : 8'd1;
    wire [7:0] eb = hb ? b[30:23] : 8'd1;

    always_ff @(posedge clk) begin
        if (rst) state <= IDLE;
        else case (state)
            IDLE:    if (start) state <= (ha & hb) ? RUN : PRE;
            PRE:     if ((r[23] | r[22]) & (mb[23] | mb[22])) state <= RUN;
            RUN:     if (cnt == CW'(CYC - 1)) state <= DONE;
            default: state <= IDLE;
        endcase
    end

    // DIV_STEPS restoring steps in one cycle.
    logic [24:0]   r_n, d;
    logic [NQ-1:0] q_n;
    logic          borrow;
    always_comb begin
        r_n = r;
        q_n = q;
        for (int i = 0; i < DIV_STEPS; i++) begin
            {borrow, d} = {1'b0, r_n} - {1'b0, 1'b0, mb};
            q_n = (q_n << 1) | NQ'(!borrow);
            r_n = (borrow ? r_n : d) << 1;
        end
    end

    always_ff @(posedge clk) begin
        case (state)
            IDLE: begin                           // free-running until start
                r    <= {1'b0, ha, a[22:0]};
                mb   <= {hb, b[22:0]};
                ex   <= 11'(ea) - 11'(eb) + 11'sd127;
                sign <= a[31] ^ b[31];
                cnt  <= '0;
            end
            PRE: begin
                if (!r[23])  r  <= r << 1;
                if (!mb[23]) mb <= mb << 1;
                ex <= ex - 11'(!r[23]) + 11'(!mb[23]);
            end
            RUN: begin
                r   <= r_n;
                q   <= q_n;
                cnt <= cnt + 1'b1;
            end
            default: ;
        endcase
    end

    wire ge = q[NQ-1];
    wire [NQ+1:0] qp = {q, 2'b00};
    assign done = (state == DONE);
    assign e    = ge ? ex : ex - 11'sd1;
    assign m    = ge ? qp[NQ+1 -: 24] : qp[NQ -: 24];
    assign g    = ge ? qp[NQ-23]      : qp[NQ-24];
    assign st   = (ge ? |qp[NQ-24:0] : |qp[NQ-25:0]) | (|r);
endmodule

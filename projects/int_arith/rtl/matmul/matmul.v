module matmul #(parameter DW = 8) (
    input                    clk,
    input                    rst_n,
    input                    in_valid,
    input      [1:0]         size_sel,
    input      [49*DW-1:0]   a_flat,
    input      [49*DW-1:0]   b_flat,
    output reg               out_valid,
    output     [49*(2*DW+3)-1:0] c_flat
);
    localparam AW = 2*DW + 3;

    // stage 0: input registers
    reg [49*DW-1:0] a_r, b_r;
    reg [1:0]       sel_r;
    always @(posedge clk) begin
        a_r <= a_flat; b_r <= b_flat; sel_r <= size_sel;
    end

    wire [3:0] n = (sel_r == 2'd0) ? 4'd3 : (sel_r == 2'd1) ? 4'd5 : 4'd7;

    reg v0, v1;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin v0 <= 0; v1 <= 0; out_valid <= 0; end
        else        begin v0 <= in_valid; v1 <= v0; out_valid <= v1; end

    genvar i, j, k;
    generate
        for (i = 0; i < 7; i = i + 1) begin : row
            for (j = 0; j < 7; j = j + 1) begin : col
                wire [7*AW-1:0] ops;
                for (k = 0; k < 7; k = k + 1) begin : pk
                    wire [DW-1:0]   ae = a_r[(i*7+k)*DW +: DW];
                    wire [DW-1:0]   be = b_r[(k*7+j)*DW +: DW];
                    wire [2*DW-1:0] pc;
                    mul_booth_csa #(.W(DW)) m (.a(ae), .b(be), .sgn(1'b1), .p(pc));

                    wire en = (i < n) && (j < n) && (k < n);
                    reg [2*DW-1:0] pr;                       // stage 1 register
                    always @(posedge clk) pr <= en ? pc : {2*DW{1'b0}};
                    assign ops[k*AW +: AW] = {{(AW-2*DW){pr[2*DW-1]}}, pr};
                end
                wire [AW-1:0] s, c, sum;
                csa_tree #(.N(7), .W(AW)) tree (.ops(ops), .s(s), .c(c));
                ksa      #(.W(AW))        add  (.a(s), .b(c), .sum(sum));

                reg [AW-1:0] cr;                             // stage 2 register
                always @(posedge clk) cr <= sum;
                assign c_flat[(i*7+j)*AW +: AW] = cr;
            end
        end
    endgenerate
endmodule

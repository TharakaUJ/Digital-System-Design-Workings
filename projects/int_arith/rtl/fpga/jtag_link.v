//============================================================================
// jtag_link.v : PC <-> FPGA link over the USB-Blaster JTAG cable
//
// The only vendor part is sld_virtual_jtag, the hook into the chip's JTAG
// port (like an I/O pin). The shift register, protocol and clock-domain
// crossing below are our own.
//
// Protocol (virtual IR, 2 bits), both frames are L bits, LSB shifted first:
//   IR = 1  WRITE : the host shifts in a command frame; on Update-DR it is
//                   copied to cmd (TCK domain) and a toggle flags it.
//   IR = 2  READ  : on Capture-DR the response frame resp is loaded into the
//                   shift register and shifted out to the host.
//
// Clock crossing: the command toggle passes a 3-flop synchronizer; cmd itself
// is stable long before the toggle arrives (it changes only on the next write),
// so it is copied without further synchronization. resp is stable while the
// host reads it (the host only reads after the operation, which takes a few
// microseconds, while a JTAG transaction takes milliseconds); the response
// carries a tag the host checks.
//============================================================================
module jtag_link #(parameter L = 304) (
    input              clk,          // system clock
    input              rst_n,
    output reg [L-1:0] cmd,          // last command (system domain)
    output reg         cmd_valid,    // one-cycle pulse: new command in cmd
    input      [L-1:0] resp,         // response frame (system domain)
    output             activity      // toggles on every command (for an LED)
);
    wire       tck, tdi;
    wire [1:0] ir_in;
    wire       cdr, sdr, udr;
    reg  [L-1:0] sr;

    sld_virtual_jtag #(
        .sld_auto_instance_index ("YES"),
        .sld_instance_index      (0),
        .sld_ir_width            (2)
    ) vj (
        .tck               (tck),
        .tdi               (tdi),
        .tdo               (sr[0]),
        .ir_in             (ir_in),
        .ir_out            (2'b00),
        .virtual_state_cdr (cdr),
        .virtual_state_sdr (sdr),
        .virtual_state_udr (udr)
    );

    // ---------------- TCK domain
    reg [L-1:0] cmd_t = {L{1'b0}};
    reg         tog_t = 1'b0;
    always @(posedge tck) begin
        if (cdr && ir_in == 2'd2) sr <= resp;
        else if (sdr)             sr <= {tdi, sr[L-1:1]};
        if (udr && ir_in == 2'd1) begin
            cmd_t <= sr;
            tog_t <= ~tog_t;
        end
    end

    // ---------------- system clock domain
    reg [2:0] tsync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tsync <= 3'b000; cmd_valid <= 1'b0; cmd <= {L{1'b0}};
        end else begin
            tsync     <= {tsync[1:0], tog_t};
            cmd_valid <= tsync[2] ^ tsync[1];
            if (tsync[2] ^ tsync[1]) cmd <= cmd_t;
        end
    end
    assign activity = tsync[2];
endmodule

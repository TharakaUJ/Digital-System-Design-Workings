`timescale 1ns/1ps
// Simulation stand-in for Intel's sld_virtual_jtag (testbench only; Quartus
// uses its own). The testbench calls dr_shift() to do what quartus_stp's
// device_virtual_ir_shift + device_virtual_dr_shift do on the real board:
// Capture-DR, len Shift-DR clocks (LSB first), Update-DR.
module sld_virtual_jtag #(
    parameter sld_auto_instance_index = "NO",
    parameter sld_instance_index      = 0,
    parameter sld_ir_width            = 1
) (
    output reg                    tck = 0,
    output reg                    tdi = 0,
    input                         tdo,
    output reg [sld_ir_width-1:0] ir_in = 0,
    input      [sld_ir_width-1:0] ir_out,
    output reg                    virtual_state_cdr = 0,
    output reg                    virtual_state_sdr = 0,
    output reg                    virtual_state_udr = 0
);
    localparam HALF = 25;   // 20 MHz TCK

    task pulse; begin #HALF tck = 1; #HALF tck = 0; end endtask

    task dr_shift;
        input  [sld_ir_width-1:0] ir;
        input  integer            len;
        input  [4095:0]           din;
        output [4095:0]           dout;
        integer i;
        begin
            ir_in = ir; dout = 0;
            virtual_state_cdr = 1; pulse; virtual_state_cdr = 0;
            virtual_state_sdr = 1;
            for (i = 0; i < len; i = i + 1) begin
                tdi = din[i];
                #1 dout[i] = tdo;            // tdo shows the bit before the edge
                pulse;
            end
            virtual_state_sdr = 0;
            virtual_state_udr = 1; pulse; virtual_state_udr = 0;
            pulse;                           // Run-Test/Idle
        end
    endtask
endmodule

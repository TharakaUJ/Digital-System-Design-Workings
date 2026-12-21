# FPGA board top: multiplier + divider over JTAG (CLI: make cli)
rtl/common/ksa.v
rtl/common/csa_tree.v
rtl/common/width_decode.v
rtl/common/ext128.v
rtl/multiplier/mul_booth_csa.v
rtl/multiplier/mul_seq.v
rtl/multiplier/mul_top.v
rtl/divider/div_restoring.v
rtl/divider/div_radix4.v
rtl/divider/div_top.v
rtl/fpga/board_io.v
rtl/fpga/jtag_link.v
rtl/fpga/fpga_arith_top.v

tb/tb_fpga_arith.v
tb/sld_virtual_jtag_sim.v

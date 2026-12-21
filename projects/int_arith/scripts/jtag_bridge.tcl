# JTAG bridge between scripts/fpga_cli.py and the board, run by Quartus:
#   quartus_stp -t scripts/jtag_bridge.tcl
# Talks over the USB-Blaster to the virtual JTAG instance in rtl/fpga/jtag_link.v.
# Line protocol on stdin / stdout (hex values, MSB first, length a multiple of 4):
#   W <len> <hex>   write a command frame (virtual IR 1)  -> OK
#   R <len>         read the response frame (virtual IR 2) -> D <hex>
#   Q               quit
# Errors are answered with "ERR <message>".

proc reply {s} { puts $s; flush stdout }

set hw ""
if {[catch {get_hardware_names} hws]} { set hws {} }
foreach h $hws {
    if {[string match "*USB-Blaster*" $h]} { set hw $h; break }
}
if {$hw eq ""} {
    reply "ERR no USB-Blaster found (seen: [expr {$hws eq {} ? {nothing} : $hws}]). Board on, cable in the BLASTER port, and 'jtagconfig' lists it?"
    exit 1
}
set dev ""
set devs [get_device_names -hardware_name $hw]
foreach d $devs {
    if {[string match "*EP4CE115*" $d]} { set dev $d; break }
}
if {$dev eq ""} { set dev [lindex $devs 0] }

if {[catch {open_device -hardware_name $hw -device_name $dev} err]} {
    reply "ERR cannot open $dev on $hw: $err"
    exit 1
}
reply "READY $hw | $dev"

# quartus_stp may hand the script a non-blocking stdin: wait for data and stop
# only at a real end of file
catch {fconfigure stdin -blocking 1 -buffering line}
while {1} {
    if {[gets stdin line] < 0} {
        if {[eof stdin]} break
        after 5
        continue
    }
    set op [lindex $line 0]
    if {$op eq "Q"} break
    if {[catch {
        device_lock -timeout 10000
        switch -- $op {
            W {
                device_virtual_ir_shift -instance_index 0 -ir_value 1 -no_captured_ir_value
                device_virtual_dr_shift -instance_index 0 -length [lindex $line 1] \
                    -dr_value [lindex $line 2] -value_in_hex -no_captured_dr_value
                set out "OK"
            }
            R {
                device_virtual_ir_shift -instance_index 0 -ir_value 2 -no_captured_ir_value
                set v [device_virtual_dr_shift -instance_index 0 -length [lindex $line 1] -value_in_hex]
                set out "D $v"
            }
            default { set out "ERR unknown command '$op'" }
        }
        device_unlock
    } err]} {
        catch {device_unlock}
        set out "ERR [string map {"\n" " "} $err]"
    }
    reply $out
}
close_device

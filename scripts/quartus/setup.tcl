# Create or refresh a Quartus project from the file list of a test.
# Driven by mk/quartus.mk; settings arrive as Q_* environment variables.
foreach {var name} {proj PROJECT rtl RTL family FAMILY device DEVICE top TOP
                    sdc SDC pins PINS defines DEFINES generics GENERICS
                    clk_port CLK_PORT clk_period CLK_PERIOD} {
    set $var [expr {[info exists ::env(Q_$name)] ? [string trim $::env(Q_$name)] : ""}]
}
package require ::quartus::project

if {[project_exists $proj]} {
    project_open -current_revision $proj
} else {
    project_new $proj
}

foreach a {SYSTEMVERILOG_FILE VERILOG_FILE VHDL_FILE SDC_FILE VERILOG_MACRO} {
    remove_all_global_assignments -name $a
}
remove_all_parameters -name *

foreach path $rtl {
    switch -- [string tolower [file extension $path]] {
        .sv     -
        .v      { set_global_assignment -name SYSTEMVERILOG_FILE $path }
        .vhd    -
        .vhdl   { set_global_assignment -name VHDL_FILE $path }
        default { puts "Warning: unknown file type: $path" }
    }
}
foreach d $defines  { set_global_assignment -name VERILOG_MACRO $d }
foreach g $generics {
    lassign [split $g =] k v
    set_parameter -name $k $v
}

set_global_assignment -name FAMILY $family
set_global_assignment -name DEVICE $device
set_global_assignment -name TOP_LEVEL_ENTITY $top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name SMART_RECOMPILE ON
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

if {$sdc eq ""} {
    # No constraints/<test>.sdc: a clock on clk_port so timing (Fmax) is meaningful
    set sdc [file normalize auto_clock.sdc]
    set fh [open $sdc w]
    puts $fh "create_clock -name $clk_port -period $clk_period \[get_ports -nowarn $clk_port\]"
    puts $fh "derive_clock_uncertainty"
    close $fh
    puts "Note: no constraints/<test>.sdc, using $clk_period ns on '$clk_port'"
}
set_global_assignment -name SDC_FILE $sdc
if {$pins ne ""} {
    remove_all_instance_assignments -name LOCATION
    remove_all_instance_assignments -name IO_STANDARD
    remove_all_instance_assignments -name VIRTUAL_PIN
    source $pins
} else {
    # No pins: every port but the clock becomes a virtual pin, so designs with
    # more ports than the device has pins still fit. Ports are found by
    # elaborating the design once.
    remove_all_instance_assignments -name LOCATION
    remove_all_instance_assignments -name VIRTUAL_PIN
    export_assignments
    load_package flow
    execute_module -tool map -args "--analysis_and_elaboration"
    set n 0
    foreach_in_collection p [get_names -filter * -node_type pin] {
        set pin [get_name_info -info full_path $p]
        if {![regexp "^${clk_port}(\\\[|$)" $pin]} {
            set_instance_assignment -name VIRTUAL_PIN ON -to $pin
            incr n
        }
    }
    puts "Note: no constraints/<test>_pins.tcl, $n ports made virtual pins (all but $clk_port)"
}

export_assignments
project_close

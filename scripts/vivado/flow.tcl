# Vivado project-mode flow, driven by mk/vivado.mk.
#   vivado -mode batch -source flow.tcl -tclargs <setup|synth|impl|bit|program>
# Settings arrive as V_* environment variables. The project lives in the
# current directory (build/vivado/<test>/), so the GUI ('make open') and the
# batch steps share it.

set action [lindex $argv 0]
foreach {var name} {
    name NAME  part PART  rtl RTL  tb TB  tb_top TB_TOP  top SYN_TOP
    xdc XDC  clk_port CLK_PORT  clk_period CLK_PERIOD  generics GENERICS
    defines DEFINES  jobs JOBS  reports REPORTS
} {
    set $var [expr {[info exists ::env(V_$name)] ? [string trim $::env(V_$name)] : ""}]
}
set xpr  [file normalize "$name.xpr"]
set ooc  [expr {$xdc eq ""}]

proc fail {msg} { puts "ERROR: $msg"; exit 1 }

# Create the project, or open it and replace its sources with the current file list
proc sync_project {} {
    global name part rtl tb tb_top top xdc ooc clk_port clk_period generics defines xpr
    if {[file exists $xpr]} {
        open_project $xpr
        set_property part $part [current_project]
    } else {
        create_project $name . -part $part
    }
    foreach fs {sources_1 sim_1 constrs_1} {
        set files [get_files -quiet -of_objects [get_filesets $fs]]
        if {[llength $files]} { remove_files -fileset $fs $files }
    }

    add_files -norecurse -fileset sources_1 $rtl
    set v_files [get_files -quiet -of_objects [get_filesets sources_1] *.v]
    if {[llength $v_files]} { set_property file_type SystemVerilog $v_files }
    set_property generic $generics [get_filesets sources_1]
    set_property verilog_define $defines [get_filesets sources_1]
    if {$top ne ""} {
        set_property top $top [get_filesets sources_1]
    } else {
        set found [lindex [find_top -fileset sources_1] 0]
        if {$found eq ""} { fail "could not find a top module; set SYN_TOP" }
        puts "Synthesis top (auto): $found"
        set_property top $found [get_filesets sources_1]
    }

    if {$tb ne ""} {
        add_files -norecurse -fileset sim_1 $tb
        set v_files [get_files -quiet -of_objects [get_filesets sim_1] *.v]
        if {[llength $v_files]} { set_property file_type SystemVerilog $v_files }
        set_property top $tb_top [get_filesets sim_1]
        set_property top_lib xil_defaultlib [get_filesets sim_1]
        set_property verilog_define $defines [get_filesets sim_1]
    }

    set synth_opts ""
    if {$ooc} {
        # No pins: synthesize out of context (no I/O buffers), clock on clk_port
        set auto [file normalize auto_clock.xdc]
        set fh [open $auto w]
        puts $fh "create_clock -period $clk_period -name $clk_port \[get_ports -quiet $clk_port\]"
        close $fh
        add_files -norecurse -fileset constrs_1 $auto
        set synth_opts "-mode out_of_context"
    } else {
        add_files -norecurse -fileset constrs_1 $xdc
    }
    set_property -name {STEPS.SYNTH_DESIGN.ARGS.MORE OPTIONS} -value $synth_opts \
        -objects [get_runs synth_1]
    update_compile_order -fileset sources_1
}

proc run_step {run {to_step ""}} {
    global jobs
    reset_run $run
    if {$to_step eq ""} {
        launch_runs $run -jobs $jobs
    } else {
        launch_runs $run -to_step $to_step -jobs $jobs
    }
    wait_on_run $run
    if {[get_property PROGRESS [get_runs $run]] ne "100%" ||
        [string match "*ERROR*" [get_property STATUS [get_runs $run]]]} {
        fail "$run failed, see [get_property DIRECTORY [get_runs $run]]/runme.log"
    }
}

proc write_reports {stage} {
    global reports
    file mkdir $reports
    report_utilization     -file $reports/${stage}_utilization.rpt
    report_utilization -hierarchical -file $reports/${stage}_utilization_hier.rpt
    report_timing_summary  -file $reports/${stage}_timing_summary.rpt
    # Worst paths, constrained or not (combinational designs have no clock)
    report_timing -max_paths 10 -nworst 1 -unique_pins -file $reports/${stage}_timing_paths.rpt
    if {$stage eq "impl"} {
        report_power -file $reports/impl_power.rpt
    }
    puts "Reports written to $reports/${stage}_*.rpt"
}

switch -- $action {
    setup {
        sync_project
    }
    synth {
        sync_project
        run_step synth_1
        open_run synth_1
        write_reports synth
    }
    impl {
        sync_project
        run_step synth_1
        run_step impl_1
        open_run impl_1
        write_reports impl
    }
    bit {
        if {$ooc} {
            fail "a bitstream needs pin constraints: add constraints/$name.xdc"
        }
        sync_project
        run_step synth_1
        run_step impl_1 write_bitstream
        open_run impl_1
        write_reports impl
        set bit [glob -nocomplain [get_property DIRECTORY [get_runs impl_1]]/*.bit]
        file copy -force [lindex $bit 0] $name.bit
        puts "Bitstream: [file normalize $name.bit]"
    }
    program {
        set bit [file normalize $name.bit]
        if {![file exists $bit]} { fail "no bitstream at $bit: run 'make bit' first" }
        open_hw_manager
        connect_hw_server -allow_non_jtag
        open_hw_target
        set dev [lindex [get_hw_devices -quiet xc7*] 0]
        if {$dev eq ""} { set dev [lindex [get_hw_devices] 0] }
        current_hw_device $dev
        refresh_hw_device -update_hw_probes false $dev
        set_property PROGRAM.FILE $bit $dev
        program_hw_devices $dev
        puts "Programmed $dev with $bit"
        close_hw_manager
    }
    default {
        fail "unknown action '$action' (setup|synth|impl|bit|program)"
    }
}

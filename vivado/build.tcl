# Creates the project, then runs synthesis, implementation and the bitstream.
# Run it with 'python tools/fpga.py', which also reads the reports.
#
# Results: build/trixel.bit and the reports in build/reports.

source [file join [file dirname [info script]] create_project.tcl]

proc run_and_check {run args} {
    launch_runs $run -jobs 4 {*}$args
    wait_on_run $run
    if {[get_property PROGRESS [get_runs $run]] ne "100%"} {
        error "$run failed, see the messages above"
    }
}

run_and_check synth_1
run_and_check impl_1 -to_step write_bitstream
open_run impl_1

set reports [file join $root build reports]
file mkdir $reports
report_utilization -file [file join $reports utilization.rpt]
report_utilization -hierarchical -file [file join $reports utilization_by_module.rpt]
report_timing_summary -file [file join $reports timing.rpt]

# The slowest path decides: slack is the time left over, negative means too slow.
set out [open [file join $reports timing.txt] w]
puts $out "setup [get_property SLACK [get_timing_paths -setup]]"
puts $out "hold [get_property SLACK [get_timing_paths -hold]]"
close $out

file copy -force [file join $project_dir trixel.runs impl_1 trixel_top.bit] \
    [file join $root build trixel.bit]

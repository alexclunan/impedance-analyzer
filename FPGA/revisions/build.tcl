# Open the project produced by the root rebuild.tcl. Never program a device.
if {$argc != 1} {error "Supply the path to the rebuilt XPR"}
set_param general.maxThreads 8
open_project [lindex $argv 0]
set n [get_files -quiet */iza_receiver.v]
if {[llength $n]!=1} {error "Expected exactly one revised receiver"}
open_bd_design [get_files full_design.bd]
if {[llength [get_bd_cells -quiet iza_rx]]!=1} {error "Receiver not connected"}
validate_bd_design
generate_target all [get_files full_design.bd]
update_compile_order -fileset sources_1
launch_runs impl_1 -to_step opt_design -jobs 4
wait_on_run impl_1
if {![string match "*opt_design Complete*" [get_property STATUS [get_runs impl_1]]]} {
 error "Implementation incomplete. Inspect run logs."
}
set checkpoint [file join [get_property DIRECTORY [get_runs impl_1]] full_design_wrapper_opt.dcp]
close_project
open_checkpoint $checkpoint
place_design
write_checkpoint placed.dcp
phys_opt_design
write_checkpoint physopt.dcp
route_design
write_checkpoint routed.dcp
if {[get_property SLACK [get_timing_paths -delay_type max -max_paths 1]] < 0} {
 report_timing -slack_lesser_than 0 -max_paths 500 -path_type summary -file initial.rpt
 phys_opt_design -directive AggressiveExplore
 write_checkpoint optimized.dcp
}
report_bus_skew -file routed_skew.rpt
report_cdc -details -file routed_cdc.rpt
report_timing -slack_lesser_than 0 -max_paths 500 -path_type summary -file violations.rpt
report_timing_summary -report_unconstrained -file routed_timing.rpt
report_utilization -file routed_utilization.rpt
report_drc -file routed_drc.rpt
foreach check {max min} {
 set path [get_timing_paths -delay_type $check -max_paths 1]
 if {![llength $path] || [get_property SLACK $path]<0} {
   error "Timing failure ($check). No SD bitstream exported."
 }
}
write_bitstream iza.bit
puts "Completed routed FPGA build. Review reports before SD deployment."

# Rebuild from XPR, or resume the successfully optimized full design in a fresh folder.
if {$argc < 1 || $argc > 2} {error "Supply rebuilt XPR or full_design_wrapper_opt.dcp and optional Explore"}
set_param general.maxThreads 8
set input [file normalize [lindex $argv 0]]
set explore [expr {[lindex $argv 1] eq "Explore"}]
if {$argc == 2 && !$explore} {error "Expected Explore"}
if {[file extension $input] eq ".xpr"} {
  open_project $input
  set n [get_files -quiet */iza_receiver.v]
  if {[llength $n]!=1} {error "Expected exactly one revised receiver"}
  open_bd_design [get_files full_design.bd]
  if {[llength [get_bd_cells -quiet iza_rx]]!=1} {error "Receiver not connected"}
  validate_bd_design
  generate_target all [get_files full_design.bd]
  update_compile_order -fileset sources_1
  launch_runs impl_1 -to_step opt_design -jobs 6
  wait_on_run impl_1
  set run [get_runs impl_1]
  puts "Implementation status: [get_property STATUS $run]"
  set checkpoint [file join [get_property DIRECTORY $run] full_design_wrapper_opt.dcp]
  close_project
} else {
  set checkpoint $input
}
# GUI status text varies for runs stopped at opt_design. Check actual Vivado
# completion markers for this run and the full checkpoint instead.
set dir [file dirname $checkpoint]
if {[file tail $checkpoint] ne "full_design_wrapper_opt.dcp" || ![file isfile $checkpoint]} {
  error "Missing optimized full design"
}
foreach stage {opt_design vivado} {
  if {![file exists [file join $dir .$stage.end.rst]] || [file exists [file join $dir .$stage.error.rst]]} {
    error "$stage incomplete. Inspect $dir/runme.log"
  }
}
open_checkpoint $checkpoint
if {$explore} {place_design -directive Explore} else {place_design}
write_checkpoint placed.dcp
if {$explore} {phys_opt_design -directive AggressiveExplore} else {phys_opt_design}
write_checkpoint physopt.dcp
if {$explore} {route_design -directive Explore} else {route_design}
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

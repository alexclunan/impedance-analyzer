# Run in a disposable, prepared build directory.
create_project -in_memory -part xc7z020clg484-2
set_part xc7z020clg484-2
source ip.tcl
set_property top iza_receiver [current_fileset]
update_compile_order -fileset sources_1
report_compile_order -file files.rpt
set fd [open clocks.xdc w]
puts $fd {create_clock -name core -period 5 [get_ports clk]
create_clock -name control -period 10 [get_ports ctrl_clk]}
close $fd
read_xdc clocks.xdc
synth_design -top iza_receiver -part xc7z020clg484-2 -mode out_of_context
report_utilization -file utilization.rpt
report_timing -max_paths 100 -nworst 1 -file paths.rpt
report_timing_summary -file timing.rpt
set worst [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
puts "Receiver synthesized. Worst setup slack $worst ns"
if {$worst < 0} {error "Receiver setup timing failed. See paths.rpt"}

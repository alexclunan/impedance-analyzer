# Vivado 2025.2 project based on the September 13 export. The receiver
# and AXI register bank are now built from FPGA/revisions. See its README.
# Run in a fresh build directory. Pass --origin_dir for the source checkout.
# Use FPGA/revisions/build.tcl to implement the resulting project.
# Set the reference directory for source file relative paths (by default the value is script directory path)
set origin_dir [file normalize [file dirname [info script]]]

# Use origin directory path location variable, if specified in the tcl shell
if { [info exists ::origin_dir_loc] } {
  set origin_dir $::origin_dir_loc
}

# Set the project name
set _xil_proj_name_ "impedance_analyzer"

# Use project name variable, if specified in the tcl shell
if { [info exists ::user_project_name] } {
  set _xil_proj_name_ $::user_project_name
}

variable script_file
set script_file "rebuild.tcl"

# Help information for this script
proc print_help {} {
  variable script_file
  puts "\nDescription:"
  puts "Recreate a Vivado project from this script. The created project will be"
  puts "functionally equivalent to the original project for which this script was"
  puts "generated. The script contains commands for creating a project, filesets,"
  puts "runs, adding/importing sources and setting properties on various objects.\n"
  puts "Syntax:"
  puts "$script_file"
  puts "$script_file -tclargs \[--origin_dir <path>\]"
  puts "$script_file -tclargs \[--project_name <name>\]"
  puts "$script_file -tclargs \[--help\]\n"
  puts "Usage:"
  puts "Name                   Description"
  puts "-------------------------------------------------------------------------"
  puts "\[--origin_dir <path>\]  Determine source file paths wrt this path. Default"
  puts "                       origin_dir path value is \".\", otherwise, the value"
  puts "                       that was set with the \"-paths_relative_to\" switch"
  puts "                       when this script was generated.\n"
  puts "\[--project_name <name>\] Create project with the specified name. Default"
  puts "                       name is the name of the project from where this"
  puts "                       script was generated.\n"
  puts "\[--help\]               Print help information for this script"
  puts "-------------------------------------------------------------------------\n"
  exit 0
}

if { $::argc > 0 } {
  for {set i 0} {$i < $::argc} {incr i} {
    set option [string trim [lindex $::argv $i]]
    switch -regexp -- $option {
      "--origin_dir"   { incr i; set origin_dir [lindex $::argv $i] }
      "--project_name" { incr i; set _xil_proj_name_ [lindex $::argv $i] }
      "--help"         { print_help }
      default {
        if { [regexp {^-} $option] } {
          puts "ERROR: Unknown option '$option' specified, please type '$script_file -tclargs --help' for usage info.\n"
          return 1
        }
      }
    }
  }
}

# Create project
create_project ${_xil_proj_name_} ./${_xil_proj_name_} -part xc7z020clg484-2

# Set the directory path for the new project
set proj_dir [get_property directory [current_project]]

# Reconstruct message rules
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {1}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {10}  -source 4
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {11}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {12}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {2}  -source 4
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {3}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {4}  -source 4
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {5}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {6}  -source 4
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {7}  -source 4
set_msg_config  -id {Route 35-}  -suppress  -ruleid {8}  -source 4
set_msg_config  -id {Route 35-13}  -suppress  -ruleid {9}  -source 4


# Set project properties
set obj [current_project]
set_property -name "board_part_repo_paths" -value "[file normalize "$::env(APPDATA)/Xilinx/Vivado/2025.2/xhub/board_store/xilinx_board_store"]" -objects $obj
if {[llength [get_board_parts -quiet trenz.biz:te0720_20_1q:part0:1.0]]} {
  set_property -name "board_part" -value "trenz.biz:te0720_20_1q:part0:1.0" -objects $obj
}
set_property -name "default_lib" -value "xil_defaultlib" -objects $obj
set_property -name "enable_resource_estimation" -value "0" -objects $obj
set_property -name "enable_vhdl_2008" -value "1" -objects $obj
set_property -name "ip_cache_permissions" -value "read write" -objects $obj
set_property -name "ip_output_repo" -value "$proj_dir/${_xil_proj_name_}.cache/ip" -objects $obj
set_property -name "mem.enable_memory_map_generation" -value "1" -objects $obj
set_property -name "platform.board_id" -value "te0720_20_1q" -objects $obj
set_property -name "revised_directory_structure" -value "1" -objects $obj
set_property -name "sim.central_dir" -value "$proj_dir/${_xil_proj_name_}.ip_user_files" -objects $obj
set_property -name "sim.ip.auto_export_scripts" -value "1" -objects $obj
set_property -name "simulator_language" -value "Mixed" -objects $obj
set_property -name "sim_compile_state" -value "1" -objects $obj
set_property -name "use_inline_hdl_ip" -value "1" -objects $obj
set_property -name "webtalk.activehdl_export_sim" -value "36" -objects $obj
set_property -name "webtalk.modelsim_export_sim" -value "37" -objects $obj
set_property -name "webtalk.questa_export_sim" -value "37" -objects $obj
set_property -name "webtalk.riviera_export_sim" -value "36" -objects $obj
set_property -name "webtalk.xsim_export_sim" -value "37" -objects $obj
set_property -name "webtalk.xsim_launch_sim" -value "65" -objects $obj
set_property -name "xpm_libraries" -value "XPM_CDC XPM_FIFO XPM_MEMORY" -objects $obj

# Create 'sources_1' fileset (if not found)
if {[string equal [get_filesets -quiet sources_1] ""]} {
  create_fileset -srcset sources_1
}

# Recreate the archived AMD cores and include the receiver in every build.
set rxdir [file normalize [file join $origin_dir FPGA revisions]]
set rxbuild [file join [get_property DIRECTORY [current_project]] receiver]
set python [expr {[info exists ::env(IZA_PYTHON)] ? $::env(IZA_PYTHON) : "python"}]
exec $python -I [file join $rxdir prepare.py] $rxbuild
source [file join $rxbuild ip.tcl]


# Set 'sources_1' fileset object
set obj [get_filesets sources_1]
set files [list \
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/trigger_engine.v"] \
]
add_files -norecurse -fileset $obj $files

# Import local files from the original project
set files [list \
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/20order_10kfp_100kfs.coe"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/adc_data_realignment.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/decimator_lpf_wrapper.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/mag_phase_calculator.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/path_delay_calibration.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator_aligner.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_adjuster.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/state_machine.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/trigger_logic.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/running_mean_subtractor.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator_slave.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_synchronizer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/testbenches/tb_phase_accumulator_slave.sv"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/mixer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/output_packetizer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/sample_hold.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/mux.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/adc_lvds_capture.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/adc_fifo_read.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/adc_bit_reorder.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/spi_rd_tristate.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/timestamp_counter.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/reset_sync.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/reset_manager.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/demod_frame_combiner.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/dac_output_wrapper.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/output_packetizer_v2.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/dac_multitone_mixer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/am_modulator.v"]\
]
set imported_files ""
foreach f $files {
  lappend imported_files [import_files -fileset sources_1 [list $f]]
}

# Set 'sources_1' fileset properties
set obj [get_filesets sources_1]
set_property -name "dataflow_viewer_settings" -value "min_width=16" -objects $obj
set_property -name "top" -value "full_design_wrapper" -objects $obj
set_property -name "top_auto_set" -value "0" -objects $obj


# Create 'constrs_1' fileset (if not found)
if {[string equal [get_filesets -quiet constrs_1] ""]} {
  create_fileset -constrset constrs_1
}

# Set 'constrs_1' fileset object
set obj [get_filesets constrs_1]

# Add/Import constrs file and set constrs file properties
set file "[file normalize "$origin_dir/FPGA/constraints/dac_test_constraints.xdc"]"
set file_imported [import_files -fileset constrs_1 [list $file]]
set file "constraints/dac_test_constraints.xdc"
set file_obj [get_files -of_objects [get_filesets constrs_1] [list "*$file"]]
set_property -name "file_type" -value "XDC" -objects $file_obj

# Add/Import constrs file and set constrs file properties
set file "[file normalize "$origin_dir/FPGA/constraints/implementation_fixes.xdc"]"
set file_imported [import_files -fileset constrs_1 [list $file]]
set file "constraints/implementation_fixes.xdc"
set file_obj [get_files -of_objects [get_filesets constrs_1] [list "*$file"]]
set_property -name "file_type" -value "XDC" -objects $file_obj

# Add/Import constrs file and set constrs file properties
set file "[file normalize "$origin_dir/FPGA/constraints/timing.xdc"]"
set file_imported [import_files -fileset constrs_1 [list $file]]
set file "constraints/timing.xdc"
set file_obj [get_files -of_objects [get_filesets constrs_1] [list "*$file"]]
set_property -name "file_type" -value "XDC" -objects $file_obj

# Set 'constrs_1' fileset properties
set obj [get_filesets constrs_1]
set_property -name "target_constrs_file" -value "[get_files [list "*constraints/dac_test_constraints.xdc"]]" -objects $obj
set_property -name "target_ucf" -value "[get_files [list "*constraints/dac_test_constraints.xdc"]]" -objects $obj

# Create 'sim_1' fileset (if not found)
if {[string equal [get_filesets -quiet sim_1] ""]} {
  create_fileset -simset sim_1
}

# Set 'sim_1' fileset object
set obj [get_filesets sim_1]
# Import local files from the original project
set files [list \
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/adc_data_realignment.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/am_modulator.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/dac_output_wrapper.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/decimator_lpf_wrapper.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/mag_phase_calculator.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/mixer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/path_delay_calibration.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator_aligner.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_adjuster.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/state_machine.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/timestamp_counter.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/trigger_logic.v"]\
 [file normalize "$::env(XILINX_VIVADO)/data/ip/xilinx/fifo_generator_v13_0/simulation/fifo_generator_vhdl_beh.vhd"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator_slave.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_synchronizer.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/phase_accumulator.v"]\
 [file normalize "${origin_dir}/FPGA/Custom Hardware Source Files/retired hardware/testbenches/tb_phase_accumulator.sv"]\
]
set imported_files ""
foreach f $files {
  lappend imported_files [import_files -fileset sim_1 [list $f]]
}

# Set 'sim_1' fileset file properties for remote files
# None

# Set 'sim_1' fileset file properties for local files
set file "simulation/fifo_generator_vhdl_beh.vhd"
set file_obj [get_files -of_objects [get_filesets sim_1] [list "*$file"]]
set_property -name "file_type" -value "VHDL" -objects $file_obj

set file "testbenches/tb_phase_accumulator.sv"
set file_obj [get_files -of_objects [get_filesets sim_1] [list "*$file"]]
set_property -name "file_type" -value "SystemVerilog" -objects $file_obj


# Set 'sim_1' fileset properties
set obj [get_filesets sim_1]
set_property -name "sim_wrapper_top" -value "1" -objects $obj
set_property -name "top" -value "tb_phase_accumulator" -objects $obj
set_property -name "top_auto_set" -value "0" -objects $obj
set_property -name "top_lib" -value "xil_defaultlib" -objects $obj



# Adding sources referenced in BDs, if not already added
if { [get_files [list sample_hold.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/sample_hold.v"]
}
if { [get_files [list mux.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/mux.v"]
}
if { [get_files [list adc_lvds_capture.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/adc_lvds_capture.v"]
}
if { [get_files [list adc_fifo_read.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/adc_fifo_read.v"]
}
if { [get_files [list adc_bit_reorder.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/adc_bit_reorder.v"]
}
if { [get_files [list spi_rd_tristate.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/spi_rd_tristate.v"]
}
if { [get_files [list timestamp_counter.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/timestamp_counter.v"]
}
if { [get_files [list reset_sync.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/reset_sync.v"]
}
if { [get_files [list reset_manager.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/reset_manager.v"]
}
if { [get_files [list demod_frame_combiner.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/demod_frame_combiner.v"]
}
if { [get_files [list dac_output_wrapper.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/dac_output_wrapper.v"]
}
if { [get_files [list output_packetizer_v2.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/output_packetizer_v2.v"]
}
if { [get_files [list dac_multitone_mixer.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/dac_multitone_mixer.v"]
}
if { [get_files [list am_modulator.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/am_modulator.v"]
}
if { [get_files [list trigger_engine.v]] == "" } {
  import_files -quiet -fileset sources_1 [list "$origin_dir/FPGA/Custom Hardware Source Files/trigger_engine.v"]
}


# Proc to create BD full_design
proc cr_bd_full_design { parentCell } {
# The design that will be created by this Tcl proc contains the following 
# module references:
# sample_hold, mux, adc_lvds_capture, adc_fifo_read, adc_bit_reorder, spi_rd_tristate, timestamp_counter, reset_manager, demod_frame_combiner, dac_output_wrapper, output_packetizer_v2, dac_multitone_mixer, am_modulator, trigger_engine, fir_coeff_loader



  # CHANGE DESIGN NAME HERE
  set design_name full_design

  common::send_gid_msg -ssname BD::TCL -id 2010 -severity "INFO" "Currently there is no design <$design_name> in project, so creating one..."

  create_bd_design $design_name

  set bCheckIPsPassed 1
  ##################################################################
  # CHECK IPs
  ##################################################################
  set bCheckIPs 1
  if { $bCheckIPs == 1 } {
     set list_check_ips "\ 
  xilinx.com:ip:processing_system7:5.5\
  xilinx.com:ip:selectio_wiz:5.1\
  xilinx.com:ip:smartconnect:1.0\
  xilinx.com:ip:proc_sys_reset:5.0\
  xilinx.com:ip:axi_gpio:2.0\
  xilinx.com:inline_hdl:ilslice:1.0\
  xilinx.com:ip:axi_dma:7.1\
  xilinx.com:ip:axis_data_fifo:2.0\
  xilinx.com:inline_hdl:ilconcat:1.0\
  xilinx.com:ip:util_ds_buf:2.2\
  xilinx.com:ip:clk_wiz:6.0\
  xilinx.com:inline_hdl:ilconstant:1.0\
  xilinx.com:ip:fifo_generator:13.2\
  xilinx.com:inline_hdl:ilvector_logic:1.0\
  xilinx.com:ip:system_ila:1.1\
  "

   set list_ips_missing ""
   common::send_gid_msg -ssname BD::TCL -id 2011 -severity "INFO" "Checking if the following IPs exist in the project's IP catalog: $list_check_ips ."

   foreach ip_vlnv $list_check_ips {
      set ip_obj [get_ipdefs -all $ip_vlnv]
      if { $ip_obj eq "" } {
         lappend list_ips_missing $ip_vlnv
      }
   }

   if { $list_ips_missing ne "" } {
      catch {common::send_gid_msg -ssname BD::TCL -id 2012 -severity "ERROR" "The following IPs are not found in the IP Catalog:\n  $list_ips_missing\n\nResolution: Please add the repository containing the IP(s) to the project." }
      set bCheckIPsPassed 0
   }

  }

  ##################################################################
  # CHECK Modules
  ##################################################################
  set bCheckModules 1
  if { $bCheckModules == 1 } {
     set list_check_mods "\ 
  sample_hold\
  mux\
  adc_lvds_capture\
  adc_fifo_read\
  adc_bit_reorder\
  spi_rd_tristate\
  timestamp_counter\
  reset_manager\
  demod_frame_combiner\
  dac_output_wrapper\
  output_packetizer_v2\
  dac_multitone_mixer\
  am_modulator\
  trigger_engine\
  iza_registers\
  iza_receiver\
  "

   set list_mods_missing ""
   common::send_gid_msg -ssname BD::TCL -id 2020 -severity "INFO" "Checking if the following modules exist in the project's sources: $list_check_mods ."

   foreach mod_vlnv $list_check_mods {
      if { [can_resolve_reference $mod_vlnv] == 0 } {
         lappend list_mods_missing $mod_vlnv
      }
   }

   if { $list_mods_missing ne "" } {
      catch {common::send_gid_msg -ssname BD::TCL -id 2021 -severity "ERROR" "The following module(s) are not found in the project: $list_mods_missing" }
      common::send_gid_msg -ssname BD::TCL -id 2022 -severity "INFO" "Please add source files for the missing module(s) above."
      set bCheckIPsPassed 0
   }
}

  if { $bCheckIPsPassed != 1 } {
    common::send_gid_msg -ssname BD::TCL -id 2023 -severity "WARNING" "Will not continue with creation of design due to the error(s) above."
    return 3
  }

  variable script_folder

  if { $parentCell eq "" } {
     set parentCell [get_bd_cells /]
  }

  # Get object for parentCell
  set parentObj [get_bd_cells $parentCell]
  if { $parentObj == "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2090 -severity "ERROR" "Unable to find parent cell <$parentCell>!"}
     return
  }

  # Make sure parentObj is hier blk
  set parentType [get_property TYPE $parentObj]
  if { $parentType ne "hier" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2091 -severity "ERROR" "Parent <$parentObj> has TYPE = <$parentType>. Expected to be <hier>."}
     return
  }

  # Save current instance; Restore later
  set oldCurInst [current_bd_instance .]

  # Set parent object as current
  current_bd_instance $parentObj


  # Create interface ports
  set DDR [ create_bd_intf_port -mode Master -vlnv xilinx.com:interface:ddrx_rtl:1.0 DDR ]

  set FIXED_IO [ create_bd_intf_port -mode Master -vlnv xilinx.com:display_processing_system7:fixedio_rtl:1.0 FIXED_IO ]

  set dac_diff_clk [ create_bd_intf_port -mode Master -vlnv xilinx.com:interface:diff_clock_rtl:1.0 dac_diff_clk ]

  set CLKin [ create_bd_intf_port -mode Slave -vlnv xilinx.com:interface:diff_clock_rtl:1.0 CLKin ]
  set_property -dict [ list \
   CONFIG.FREQ_HZ {200000000} \
   ] $CLKin


  # Create ports
  set dac_data_p [ create_bd_port -dir O -from 7 -to 0 dac_data_p ]
  set dac_data_n [ create_bd_port -dir O -from 7 -to 0 dac_data_n ]
  set adc_sdio [ create_bd_port -dir IO -type data adc_sdio ]
  set PCB_control_signals [ create_bd_port -dir O -from 9 -to 0 PCB_control_signals ]
  set dac_sdi [ create_bd_port -dir I -type data dac_sdi ]
  set adc_inputp [ create_bd_port -dir I -from 8 -to 0 -type data adc_inputp ]
  set adc_inputn [ create_bd_port -dir I -from 8 -to 0 -type data adc_inputn ]
  set framen [ create_bd_port -dir O -from 0 -to 0 framen ]
  set framep [ create_bd_port -dir O -from 0 -to 0 framep ]
  set adc_clk_p [ create_bd_port -dir I adc_clk_p ]
  set adc_clk_n [ create_bd_port -dir I adc_clk_n ]
  set trigger_out_0 [ create_bd_port -dir O -from 1 -to 0 trigger_out_0 ]

  # Create instance: processing_system7_0, and set properties
  set processing_system7_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 processing_system7_0 ]
  set_property -dict [list \
    CONFIG.PCW_ACT_APU_PERIPHERAL_FREQMHZ {666.666687} \
    CONFIG.PCW_ACT_CAN_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_DCI_PERIPHERAL_FREQMHZ {10.158730} \
    CONFIG.PCW_ACT_ENET0_PERIPHERAL_FREQMHZ {125.000000} \
    CONFIG.PCW_ACT_ENET1_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_FPGA1_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_FPGA2_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_FPGA3_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_PCAP_PERIPHERAL_FREQMHZ {200.000000} \
    CONFIG.PCW_ACT_QSPI_PERIPHERAL_FREQMHZ {200.000000} \
    CONFIG.PCW_ACT_SDIO_PERIPHERAL_FREQMHZ {100.000000} \
    CONFIG.PCW_ACT_SMC_PERIPHERAL_FREQMHZ {10.000000} \
    CONFIG.PCW_ACT_SPI_PERIPHERAL_FREQMHZ {166.666672} \
    CONFIG.PCW_ACT_TPIU_PERIPHERAL_FREQMHZ {200.000000} \
    CONFIG.PCW_ACT_TTC0_CLK0_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_TTC0_CLK1_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_TTC0_CLK2_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_TTC1_CLK0_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_TTC1_CLK1_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_TTC1_CLK2_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_ACT_UART_PERIPHERAL_FREQMHZ {100.000000} \
    CONFIG.PCW_ACT_WDT_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_CLK0_FREQ {10000000} \
    CONFIG.PCW_CLK1_FREQ {10000000} \
    CONFIG.PCW_CLK2_FREQ {10000000} \
    CONFIG.PCW_CLK3_FREQ {10000000} \
    CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
    CONFIG.PCW_DDR_RAM_HIGHADDR {0x3FFFFFFF} \
    CONFIG.PCW_ENET0_ENET0_IO {MIO 16 .. 27} \
    CONFIG.PCW_ENET0_GRP_MDIO_ENABLE {1} \
    CONFIG.PCW_ENET0_GRP_MDIO_IO {MIO 52 .. 53} \
    CONFIG.PCW_ENET0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_ENET0_PERIPHERAL_FREQMHZ {1000 Mbps} \
    CONFIG.PCW_ENET_RESET_ENABLE {0} \
    CONFIG.PCW_EN_CLK0_PORT {0} \
    CONFIG.PCW_EN_EMIO_CD_SDIO1 {0} \
    CONFIG.PCW_EN_EMIO_I2C1 {1} \
    CONFIG.PCW_EN_EMIO_SDIO1 {0} \
    CONFIG.PCW_EN_EMIO_SPI0 {1} \
    CONFIG.PCW_EN_EMIO_SPI1 {1} \
    CONFIG.PCW_EN_EMIO_TTC0 {1} \
    CONFIG.PCW_EN_EMIO_TTC1 {1} \
    CONFIG.PCW_EN_EMIO_UART0 {0} \
    CONFIG.PCW_EN_EMIO_WDT {1} \
    CONFIG.PCW_EN_EMIO_WP_SDIO1 {0} \
    CONFIG.PCW_EN_ENET0 {1} \
    CONFIG.PCW_EN_GPIO {1} \
    CONFIG.PCW_EN_I2C0 {1} \
    CONFIG.PCW_EN_I2C1 {1} \
    CONFIG.PCW_EN_QSPI {1} \
    CONFIG.PCW_EN_SDIO0 {1} \
    CONFIG.PCW_EN_SDIO1 {1} \
    CONFIG.PCW_EN_SPI0 {1} \
    CONFIG.PCW_EN_SPI1 {1} \
    CONFIG.PCW_EN_TTC0 {1} \
    CONFIG.PCW_EN_TTC1 {1} \
    CONFIG.PCW_EN_UART0 {1} \
    CONFIG.PCW_EN_UART1 {1} \
    CONFIG.PCW_EN_USB0 {1} \
    CONFIG.PCW_EN_WDT {1} \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {200} \
    CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} \
    CONFIG.PCW_GPIO_MIO_GPIO_IO {MIO} \
    CONFIG.PCW_I2C0_GRP_INT_ENABLE {0} \
    CONFIG.PCW_I2C0_I2C0_IO {MIO 10 .. 11} \
    CONFIG.PCW_I2C0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_I2C1_I2C1_IO {EMIO} \
    CONFIG.PCW_I2C1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_I2C_PERIPHERAL_FREQMHZ {111.111115} \
    CONFIG.PCW_I2C_RESET_ENABLE {0} \
    CONFIG.PCW_IRQ_F2P_INTR {1} \
    CONFIG.PCW_MIO_0_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_0_PULLUP {enabled} \
    CONFIG.PCW_MIO_0_SLEW {slow} \
    CONFIG.PCW_MIO_10_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_10_PULLUP {enabled} \
    CONFIG.PCW_MIO_10_SLEW {slow} \
    CONFIG.PCW_MIO_11_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_11_PULLUP {enabled} \
    CONFIG.PCW_MIO_11_SLEW {slow} \
    CONFIG.PCW_MIO_12_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_12_PULLUP {enabled} \
    CONFIG.PCW_MIO_12_SLEW {slow} \
    CONFIG.PCW_MIO_13_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_13_PULLUP {enabled} \
    CONFIG.PCW_MIO_13_SLEW {slow} \
    CONFIG.PCW_MIO_14_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_14_PULLUP {enabled} \
    CONFIG.PCW_MIO_14_SLEW {slow} \
    CONFIG.PCW_MIO_15_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_15_PULLUP {enabled} \
    CONFIG.PCW_MIO_15_SLEW {slow} \
    CONFIG.PCW_MIO_16_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_16_PULLUP {enabled} \
    CONFIG.PCW_MIO_16_SLEW {slow} \
    CONFIG.PCW_MIO_17_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_17_PULLUP {enabled} \
    CONFIG.PCW_MIO_17_SLEW {slow} \
    CONFIG.PCW_MIO_18_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_18_PULLUP {enabled} \
    CONFIG.PCW_MIO_18_SLEW {slow} \
    CONFIG.PCW_MIO_19_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_19_PULLUP {enabled} \
    CONFIG.PCW_MIO_19_SLEW {slow} \
    CONFIG.PCW_MIO_1_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_1_PULLUP {enabled} \
    CONFIG.PCW_MIO_1_SLEW {slow} \
    CONFIG.PCW_MIO_20_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_20_PULLUP {enabled} \
    CONFIG.PCW_MIO_20_SLEW {slow} \
    CONFIG.PCW_MIO_21_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_21_PULLUP {enabled} \
    CONFIG.PCW_MIO_21_SLEW {slow} \
    CONFIG.PCW_MIO_22_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_22_PULLUP {enabled} \
    CONFIG.PCW_MIO_22_SLEW {slow} \
    CONFIG.PCW_MIO_23_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_23_PULLUP {enabled} \
    CONFIG.PCW_MIO_23_SLEW {slow} \
    CONFIG.PCW_MIO_24_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_24_PULLUP {enabled} \
    CONFIG.PCW_MIO_24_SLEW {slow} \
    CONFIG.PCW_MIO_25_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_25_PULLUP {enabled} \
    CONFIG.PCW_MIO_25_SLEW {slow} \
    CONFIG.PCW_MIO_26_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_26_PULLUP {enabled} \
    CONFIG.PCW_MIO_26_SLEW {slow} \
    CONFIG.PCW_MIO_27_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_27_PULLUP {enabled} \
    CONFIG.PCW_MIO_27_SLEW {slow} \
    CONFIG.PCW_MIO_28_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_28_PULLUP {enabled} \
    CONFIG.PCW_MIO_28_SLEW {slow} \
    CONFIG.PCW_MIO_29_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_29_PULLUP {enabled} \
    CONFIG.PCW_MIO_29_SLEW {slow} \
    CONFIG.PCW_MIO_2_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_2_SLEW {slow} \
    CONFIG.PCW_MIO_30_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_30_PULLUP {enabled} \
    CONFIG.PCW_MIO_30_SLEW {slow} \
    CONFIG.PCW_MIO_31_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_31_PULLUP {enabled} \
    CONFIG.PCW_MIO_31_SLEW {slow} \
    CONFIG.PCW_MIO_32_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_32_PULLUP {enabled} \
    CONFIG.PCW_MIO_32_SLEW {slow} \
    CONFIG.PCW_MIO_33_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_33_PULLUP {enabled} \
    CONFIG.PCW_MIO_33_SLEW {slow} \
    CONFIG.PCW_MIO_34_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_34_PULLUP {enabled} \
    CONFIG.PCW_MIO_34_SLEW {slow} \
    CONFIG.PCW_MIO_35_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_35_PULLUP {enabled} \
    CONFIG.PCW_MIO_35_SLEW {slow} \
    CONFIG.PCW_MIO_36_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_36_PULLUP {enabled} \
    CONFIG.PCW_MIO_36_SLEW {slow} \
    CONFIG.PCW_MIO_37_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_37_PULLUP {enabled} \
    CONFIG.PCW_MIO_37_SLEW {slow} \
    CONFIG.PCW_MIO_38_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_38_PULLUP {enabled} \
    CONFIG.PCW_MIO_38_SLEW {slow} \
    CONFIG.PCW_MIO_39_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_39_PULLUP {enabled} \
    CONFIG.PCW_MIO_39_SLEW {slow} \
    CONFIG.PCW_MIO_3_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_3_SLEW {slow} \
    CONFIG.PCW_MIO_40_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_40_PULLUP {disabled} \
    CONFIG.PCW_MIO_40_SLEW {slow} \
    CONFIG.PCW_MIO_41_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_41_PULLUP {disabled} \
    CONFIG.PCW_MIO_41_SLEW {slow} \
    CONFIG.PCW_MIO_42_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_42_PULLUP {disabled} \
    CONFIG.PCW_MIO_42_SLEW {slow} \
    CONFIG.PCW_MIO_43_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_43_PULLUP {disabled} \
    CONFIG.PCW_MIO_43_SLEW {slow} \
    CONFIG.PCW_MIO_44_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_44_PULLUP {disabled} \
    CONFIG.PCW_MIO_44_SLEW {slow} \
    CONFIG.PCW_MIO_45_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_45_PULLUP {disabled} \
    CONFIG.PCW_MIO_45_SLEW {slow} \
    CONFIG.PCW_MIO_46_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_46_PULLUP {enabled} \
    CONFIG.PCW_MIO_46_SLEW {slow} \
    CONFIG.PCW_MIO_47_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_47_PULLUP {enabled} \
    CONFIG.PCW_MIO_47_SLEW {slow} \
    CONFIG.PCW_MIO_48_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_48_PULLUP {enabled} \
    CONFIG.PCW_MIO_48_SLEW {slow} \
    CONFIG.PCW_MIO_49_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_49_PULLUP {enabled} \
    CONFIG.PCW_MIO_49_SLEW {slow} \
    CONFIG.PCW_MIO_4_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_4_SLEW {slow} \
    CONFIG.PCW_MIO_50_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_50_PULLUP {enabled} \
    CONFIG.PCW_MIO_50_SLEW {slow} \
    CONFIG.PCW_MIO_51_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_51_PULLUP {enabled} \
    CONFIG.PCW_MIO_51_SLEW {slow} \
    CONFIG.PCW_MIO_52_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_52_PULLUP {enabled} \
    CONFIG.PCW_MIO_52_SLEW {slow} \
    CONFIG.PCW_MIO_53_IOTYPE {LVCMOS 1.8V} \
    CONFIG.PCW_MIO_53_PULLUP {enabled} \
    CONFIG.PCW_MIO_53_SLEW {slow} \
    CONFIG.PCW_MIO_5_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_5_SLEW {slow} \
    CONFIG.PCW_MIO_6_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_6_SLEW {slow} \
    CONFIG.PCW_MIO_7_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_7_SLEW {slow} \
    CONFIG.PCW_MIO_8_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_8_SLEW {slow} \
    CONFIG.PCW_MIO_9_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_9_PULLUP {enabled} \
    CONFIG.PCW_MIO_9_SLEW {slow} \
    CONFIG.PCW_MIO_TREE_PERIPHERALS {GPIO#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#GPIO#Quad SPI Flash#GPIO#I2C 0#I2C 0#UART 1#UART 1#UART 0#UART 0#Enet\
0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#Enet 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#USB 0#SD 0#SD 0#SD 0#SD 0#SD 0#SD 0#SD 1#SD 1#SD 1#SD 1#SD\
1#SD 1#Enet 0#Enet 0} \
    CONFIG.PCW_MIO_TREE_SIGNALS {gpio[0]#qspi0_ss_b#qspi0_io[0]#qspi0_io[1]#qspi0_io[2]#qspi0_io[3]/HOLD_B#qspi0_sclk#gpio[7]#qspi_fbclk#gpio[9]#scl#sda#tx#rx#rx#tx#tx_clk#txd[0]#txd[1]#txd[2]#txd[3]#tx_ctl#rx_clk#rxd[0]#rxd[1]#rxd[2]#rxd[3]#rx_ctl#data[4]#dir#stp#nxt#data[0]#data[1]#data[2]#data[3]#clk#data[5]#data[6]#data[7]#clk#cmd#data[0]#data[1]#data[2]#data[3]#data[0]#cmd#clk#data[1]#data[2]#data[3]#mdc#mdio}\
\
    CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} \
    CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 1.8V} \
    CONFIG.PCW_QSPI_GRP_FBCLK_ENABLE {1} \
    CONFIG.PCW_QSPI_GRP_FBCLK_IO {MIO 8} \
    CONFIG.PCW_QSPI_GRP_IO1_ENABLE {0} \
    CONFIG.PCW_QSPI_GRP_SINGLE_SS_ENABLE {1} \
    CONFIG.PCW_QSPI_GRP_SINGLE_SS_IO {MIO 1 .. 6} \
    CONFIG.PCW_QSPI_GRP_SS1_ENABLE {0} \
    CONFIG.PCW_QSPI_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_QSPI_PERIPHERAL_FREQMHZ {200} \
    CONFIG.PCW_QSPI_QSPI_IO {MIO 1 .. 6} \
    CONFIG.PCW_SD0_GRP_CD_ENABLE {0} \
    CONFIG.PCW_SD0_GRP_POW_ENABLE {0} \
    CONFIG.PCW_SD0_GRP_WP_ENABLE {0} \
    CONFIG.PCW_SD0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_SD0_SD0_IO {MIO 40 .. 45} \
    CONFIG.PCW_SD1_GRP_CD_ENABLE {0} \
    CONFIG.PCW_SD1_GRP_POW_ENABLE {0} \
    CONFIG.PCW_SD1_GRP_WP_ENABLE {0} \
    CONFIG.PCW_SD1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_SD1_SD1_IO {MIO 46 .. 51} \
    CONFIG.PCW_SDIO_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_SDIO_PERIPHERAL_VALID {1} \
    CONFIG.PCW_SINGLE_QSPI_DATA_MODE {x4} \
    CONFIG.PCW_SPI0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_SPI0_SPI0_IO {EMIO} \
    CONFIG.PCW_SPI1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_SPI1_SPI1_IO {EMIO} \
    CONFIG.PCW_SPI_PERIPHERAL_FREQMHZ {166.666666} \
    CONFIG.PCW_SPI_PERIPHERAL_VALID {1} \
    CONFIG.PCW_TTC0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_TTC0_TTC0_IO {EMIO} \
    CONFIG.PCW_TTC1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_TTC1_TTC1_IO {EMIO} \
    CONFIG.PCW_TTC_PERIPHERAL_FREQMHZ {50} \
    CONFIG.PCW_UART0_GRP_FULL_ENABLE {0} \
    CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15} \
    CONFIG.PCW_UART1_GRP_FULL_ENABLE {0} \
    CONFIG.PCW_UART1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_UART1_UART1_IO {MIO 12 .. 13} \
    CONFIG.PCW_UART_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_UART_PERIPHERAL_VALID {1} \
    CONFIG.PCW_UIPARAM_ACT_DDR_FREQ_MHZ {533.333374} \
    CONFIG.PCW_UIPARAM_DDR_BL {8} \
    CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
    CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41J256M16 RE-125} \
    CONFIG.PCW_USB0_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_USB0_USB0_IO {MIO 28 .. 39} \
    CONFIG.PCW_USB_RESET_ENABLE {0} \
    CONFIG.PCW_USE_FABRIC_INTERRUPT {1} \
    CONFIG.PCW_USE_S_AXI_HP0 {1} \
    CONFIG.PCW_USE_S_AXI_HP1 {1} \
    CONFIG.PCW_WDT_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_WDT_WDT_IO {EMIO} \
  ] $processing_system7_0


  # Create instance: dac_data_out, and set properties
  set dac_data_out [ create_bd_cell -type ip -vlnv xilinx.com:ip:selectio_wiz:5.1 dac_data_out ]
  set_property -dict [list \
    CONFIG.BUS_DIR {OUTPUTS} \
    CONFIG.BUS_IO_STD {LVDS_25} \
    CONFIG.BUS_SIG_TYPE {DIFF} \
    CONFIG.CLK_FWD {false} \
    CONFIG.CLK_FWD_IO_STD {DIFF_HSTL_I} \
    CONFIG.CLK_FWD_SIG_TYPE {DIFF} \
    CONFIG.SELIO_ACTIVE_EDGE {DDR} \
    CONFIG.SELIO_BUS_IN_DELAY {NONE} \
    CONFIG.SELIO_CLK_BUF {MMCM} \
    CONFIG.SELIO_CLK_IO_STD {LVDS_25} \
    CONFIG.SELIO_CLK_SIG_TYPE {DIFF} \
    CONFIG.SELIO_INTERFACE_TYPE {NETWORKING} \
    CONFIG.SELIO_ODDR_ALIGNMENT {OPPOSITE_EDGE} \
    CONFIG.SERIALIZATION_FACTOR {4} \
    CONFIG.SYSTEM_DATA_WIDTH {8} \
  ] $dac_data_out


  # Create instance: axi_smc, and set properties
  set axi_smc [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 axi_smc ]
  set_property -dict [list \
    CONFIG.NUM_MI {4} \
    CONFIG.NUM_SI {1} \
  ] $axi_smc


  # Create instance: rst_ps7_0_200M, and set properties
  set rst_ps7_0_200M [ create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_ps7_0_200M ]

  # Create instance: axi_gpio_0, and set properties
  set axi_gpio_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_0 ]
  set_property -dict [list \
    CONFIG.C_ALL_INPUTS {1} \
    CONFIG.C_GPIO_WIDTH {16} \
    CONFIG.C_IS_DUAL {1} CONFIG.C_ALL_INPUTS_2 {1} CONFIG.C_GPIO2_WIDTH {32} \
  ] $axi_gpio_0


  # Create instance: test_en, and set properties
  set test_en [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 test_en ]
  set_property CONFIG.DIN_TO {8} $test_en


  # Create instance: axi_dma_0, and set properties
  set axi_dma_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma:7.1 axi_dma_0 ]
  set_property -dict [list \
    CONFIG.c_include_mm2s {0} \
    CONFIG.c_include_s2mm_dre {0} \
    CONFIG.c_include_sg {0} \
    CONFIG.c_micro_dma {0} \
    CONFIG.c_sg_length_width {16} \
  ] $axi_dma_0


  # Create instance: axis_data_fifo_0, and set properties
  set axis_data_fifo_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_data_fifo:2.0 axis_data_fifo_0 ]
  set_property -dict [list \
    CONFIG.FIFO_DEPTH {256} \
    CONFIG.HAS_AEMPTY {1} \
    CONFIG.HAS_PROG_EMPTY {1} \
    CONFIG.HAS_RD_DATA_COUNT {1} \
    CONFIG.HAS_TLAST {1} \
    CONFIG.IS_ACLK_ASYNC {1} \
    CONFIG.PROG_EMPTY_THRESH {251} \
    CONFIG.TDATA_NUM_BYTES {2} \
  ] $axis_data_fifo_0


  # Create instance: ilconcat_1, and set properties
  set ilconcat_1 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconcat:1.0 ilconcat_1 ]
  set_property CONFIG.NUM_PORTS {3} $ilconcat_1


  # Create instance: smartconnect_0, and set properties
  set smartconnect_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 smartconnect_0 ]
  set_property -dict [list \
    CONFIG.NUM_CLKS {3} \
    CONFIG.NUM_MI {2} \
  ] $smartconnect_0


  # Create instance: sample_hold_0, and set properties
  set block_name sample_hold
  set block_cell_name sample_hold_0
  if { [catch {set sample_hold_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $sample_hold_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: PCB_control_signals, and set properties
  set PCB_control_signals [ create_bd_cell -type ip -vlnv xilinx.com:ip:selectio_wiz:5.1 PCB_control_signals ]
  set_property -dict [list \
    CONFIG.BUS_DIR {OUTPUTS} \
    CONFIG.BUS_IO_STD {LVCMOS25} \
    CONFIG.CLK_FWD_IO_STD {LVCMOS25} \
    CONFIG.SELIO_BUS_IN_DELAY {NONE} \
    CONFIG.SELIO_CLK_BUF {MMCM} \
    CONFIG.SELIO_CLK_IO_STD {LVCMOS25} \
    CONFIG.SELIO_INTERFACE_TYPE {NETWORKING} \
    CONFIG.SERIALIZATION_FACTOR {4} \
    CONFIG.SYSTEM_DATA_WIDTH {10} \
  ] $PCB_control_signals


  # Create instance: PGA_SPI, and set properties
  set PGA_SPI [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconcat:1.0 PGA_SPI ]
  set_property -dict [list \
    CONFIG.IN0_WIDTH {4} \
    CONFIG.NUM_PORTS {7} \
  ] $PGA_SPI


  # Create instance: adc_sdio_buf, and set properties
  set adc_sdio_buf [ create_bd_cell -type ip -vlnv xilinx.com:ip:util_ds_buf:2.2 adc_sdio_buf ]
  set_property CONFIG.C_BUF_TYPE {IOBUF} $adc_sdio_buf


  # Create instance: PGA_gain, and set properties
  set PGA_gain [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 PGA_gain ]
  set_property CONFIG.DIN_FROM {3} $PGA_gain


  # Create instance: mux_0, and set properties
  set block_name mux
  set block_cell_name mux_0
  if { [catch {set mux_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $mux_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
    set_property -dict [list \
    CONFIG.N {2} \
    CONFIG.SEL_BITS {1} \
  ] $mux_0


  # Create instance: adc_in_synthesized_in, and set properties
  set adc_in_synthesized_in [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconcat:1.0 adc_in_synthesized_in ]
  set_property -dict [list \
    CONFIG.IN0_WIDTH {16} \
    CONFIG.IN1_WIDTH {16} \
  ] $adc_in_synthesized_in


  # Create instance: am_mod1_adc_in0, and set properties
  set am_mod1_adc_in0 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 am_mod1_adc_in0 ]
  set_property CONFIG.DIN_TO {6} $am_mod1_adc_in0


  # Create instance: main_clk_wiz, and set properties
  set main_clk_wiz [ create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz:6.0 main_clk_wiz ]
  set_property -dict [list \
    CONFIG.CLKIN1_JITTER_PS {5.0} \
    CONFIG.CLKIN1_UI_JITTER {0.001} \
    CONFIG.CLKIN2_JITTER_PS {1000000.0} \
    CONFIG.CLKIN2_UI_JITTER {0.010} \
    CONFIG.CLKOUT1_JITTER {86.436} \
    CONFIG.CLKOUT1_PHASE_ERROR {76.281} \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {200.000} \
    CONFIG.CLKOUT2_JITTER {98.807} \
    CONFIG.CLKOUT2_PHASE_ERROR {76.281} \
    CONFIG.CLKOUT2_REQUESTED_OUT_FREQ {100.000} \
    CONFIG.CLKOUT2_REQUESTED_PHASE {0} \
    CONFIG.CLKOUT2_USED {true} \
    CONFIG.JITTER_OPTIONS {UI} \
    CONFIG.JITTER_SEL {Min_O_Jitter} \
    CONFIG.MMCM_BANDWIDTH {HIGH} \
    CONFIG.MMCM_CLKFBOUT_MULT_F {7.000} \
    CONFIG.MMCM_CLKIN1_PERIOD {5.000} \
    CONFIG.MMCM_CLKIN2_PERIOD {10.000} \
    CONFIG.MMCM_CLKOUT0_DIVIDE_F {7.000} \
    CONFIG.MMCM_CLKOUT1_DIVIDE {14} \
    CONFIG.MMCM_CLKOUT1_PHASE {0.000} \
    CONFIG.MMCM_REF_JITTER1 {0.001} \
    CONFIG.MMCM_REF_JITTER2 {0.010} \
    CONFIG.NUM_OUT_CLKS {2} \
    CONFIG.PRIM_IN_FREQ {200.000} \
    CONFIG.PRIM_SOURCE {Differential_clock_capable_pin} \
    CONFIG.SECONDARY_SOURCE {Single_ended_clock_capable_pin} \
    CONFIG.USE_INCLK_SWITCHOVER {false} \
    CONFIG.USE_LOCKED {false} \
    CONFIG.USE_RESET {false} \
  ] $main_clk_wiz


  # Create instance: const_high, and set properties
  set const_high [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 const_high ]
  set_property -dict [list \
    CONFIG.CONST_VAL {1} \
    CONFIG.CONST_WIDTH {1} \
  ] $const_high


  # Create instance: fifo_generator_0, and set properties
  set fifo_generator_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:fifo_generator:13.2 fifo_generator_0 ]
  set_property -dict [list \
    CONFIG.Fifo_Implementation {Independent_Clocks_Block_RAM} \
    CONFIG.Full_Flags_Reset_Value {0} \
    CONFIG.Input_Depth {32} \
    CONFIG.Performance_Options {First_Word_Fall_Through} \
  ] $fifo_generator_0


  # Create instance: ilvector_logic_0, and set properties
  set ilvector_logic_0 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilvector_logic:1.0 ilvector_logic_0 ]
  set_property -dict [list \
    CONFIG.C_OPERATION {not} \
    CONFIG.C_SIZE {1} \
  ] $ilvector_logic_0


  # Create instance: frame_out, and set properties
  set frame_out [ create_bd_cell -type ip -vlnv xilinx.com:ip:selectio_wiz:5.1 frame_out ]
  set_property -dict [list \
    CONFIG.BUS_DIR {OUTPUTS} \
    CONFIG.BUS_IO_STD {LVDS_25} \
    CONFIG.BUS_SIG_TYPE {DIFF} \
    CONFIG.CLK_FWD_IO_STD {LVDS_25} \
    CONFIG.CLK_FWD_SIG_TYPE {DIFF} \
    CONFIG.SELIO_BUS_IN_DELAY {NONE} \
    CONFIG.SELIO_CLK_BUF {MMCM} \
    CONFIG.SELIO_CLK_IO_STD {LVDS_25} \
    CONFIG.SELIO_CLK_SIG_TYPE {DIFF} \
    CONFIG.SELIO_INTERFACE_TYPE {NETWORKING} \
    CONFIG.SERIALIZATION_FACTOR {4} \
    CONFIG.SYSTEM_DATA_WIDTH {1} \
  ] $frame_out


  # Create instance: dac_clk_out, and set properties
  set dac_clk_out [ create_bd_cell -type ip -vlnv xilinx.com:ip:selectio_wiz:5.1 dac_clk_out ]
  set_property -dict [list \
    CONFIG.BUS_DIR {OUTPUTS} \
    CONFIG.BUS_IO_STD {LVDS_25} \
    CONFIG.BUS_SIG_TYPE {DIFF} \
    CONFIG.CLK_FWD {true} \
    CONFIG.CLK_FWD_IO_STD {LVDS_25} \
    CONFIG.CLK_FWD_SIG_TYPE {DIFF} \
    CONFIG.CONFIG_CLK_FWD {true} \
    CONFIG.SELIO_BUS_IN_DELAY {NONE} \
    CONFIG.SELIO_CLK_BUF {MMCM} \
    CONFIG.SELIO_CLK_IO_STD {LVDS_25} \
    CONFIG.SELIO_CLK_SIG_TYPE {DIFF} \
    CONFIG.SELIO_INTERFACE_TYPE {NETWORKING} \
    CONFIG.SERIALIZATION_FACTOR {4} \
    CONFIG.SYSTEM_DATA_WIDTH {1} \
  ] $dac_clk_out


  # Create instance: adc_lvds_capture_0, and set properties
  set block_name adc_lvds_capture
  set block_cell_name adc_lvds_capture_0
  if { [catch {set adc_lvds_capture_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $adc_lvds_capture_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: adc_fifo_read_0, and set properties
  set block_name adc_fifo_read
  set block_cell_name adc_fifo_read_0
  if { [catch {set adc_fifo_read_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $adc_fifo_read_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: adc_bit_reorder_0, and set properties
  set block_name adc_bit_reorder
  set block_cell_name adc_bit_reorder_0
  if { [catch {set adc_bit_reorder_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $adc_bit_reorder_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: spi_rd_tristate_1, and set properties
  set block_name spi_rd_tristate
  set block_cell_name spi_rd_tristate_1
  if { [catch {set spi_rd_tristate_1 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $spi_rd_tristate_1 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: const_low, and set properties
  set const_low [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 const_low ]
  set_property -dict [list \
    CONFIG.CONST_VAL {0} \
    CONFIG.CONST_WIDTH {1} \
  ] $const_low


  # Create instance: timestamp_counter_1, and set properties
  set block_name timestamp_counter
  set block_cell_name timestamp_counter_1
  if { [catch {set timestamp_counter_1 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $timestamp_counter_1 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: proc_sys_reset_0, and set properties
  set proc_sys_reset_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 proc_sys_reset_0 ]
  set_property -dict [list \
    CONFIG.C_NUM_INTERCONNECT_ARESETN {1} \
    CONFIG.C_NUM_PERP_ARESETN {1} \
  ] $proc_sys_reset_0


  # Create instance: AXI_register_file_1, and set properties
  set AXI_register_file_1 [create_bd_cell -type module -reference iza_registers AXI_register_file_1]

  # Create instance: reset_manager_0, and set properties
  set block_name reset_manager
  set block_cell_name reset_manager_0
  if { [catch {set reset_manager_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $reset_manager_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: CH0_fcw, and set properties
  set CH0_fcw [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH0_fcw ]
  set_property CONFIG.DIN_FROM {15} $CH0_fcw


  # Create instance: CH0_amplitude, and set properties
  set CH0_amplitude [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH0_amplitude ]
  set_property -dict [list \
    CONFIG.DIN_FROM {31} \
    CONFIG.DIN_TO {16} \
  ] $CH0_amplitude


  # Create instance: CH1_fcw, and set properties
  set CH1_fcw [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH1_fcw ]
  set_property CONFIG.DIN_FROM {15} $CH1_fcw


  # Create instance: CH1_amplitude, and set properties
  set CH1_amplitude [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH1_amplitude ]
  set_property -dict [list \
    CONFIG.DIN_FROM {31} \
    CONFIG.DIN_TO {16} \
  ] $CH1_amplitude


  # Create instance: axis_data_fifo_2, and set properties
  set axis_data_fifo_2 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axis_data_fifo:2.0 axis_data_fifo_2 ]
  set_property -dict [list \
    CONFIG.FIFO_DEPTH {128} \
    CONFIG.IS_ACLK_ASYNC {1} \
    CONFIG.TDATA_NUM_BYTES {36} \
  ] $axis_data_fifo_2


  # Create instance: CH2_amplitude, and set properties
  set CH2_amplitude [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH2_amplitude ]
  set_property -dict [list \
    CONFIG.DIN_FROM {31} \
    CONFIG.DIN_TO {16} \
  ] $CH2_amplitude


  # Create instance: CH2_fcw, and set properties
  set CH2_fcw [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH2_fcw ]
  set_property CONFIG.DIN_FROM {15} $CH2_fcw


  # Create instance: CH3_amplitude, and set properties
  set CH3_amplitude [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH3_amplitude ]
  set_property -dict [list \
    CONFIG.DIN_FROM {31} \
    CONFIG.DIN_TO {16} \
  ] $CH3_amplitude


  # Create instance: CH3_fcw, and set properties
  set CH3_fcw [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 CH3_fcw ]
  set_property CONFIG.DIN_FROM {15} $CH3_fcw


  # Create instance: records_per_packet, and set properties
  set records_per_packet [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 records_per_packet ]
  set_property CONFIG.DIN_FROM {7} $records_per_packet


  # Create instance: channel_mask, and set properties
  set channel_mask [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 channel_mask ]
  set_property -dict [list \
    CONFIG.DIN_FROM {8} \
    CONFIG.DIN_TO {4} \
  ] $channel_mask


  # Create instance: tx_en, and set properties
  set tx_en [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 tx_en ]
  set_property CONFIG.DIN_FROM {3} $tx_en


  # Create instance: ilslice_0, and set properties
  set ilslice_0 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 ilslice_0 ]
  set_property CONFIG.DIN_FROM {15} $ilslice_0


  set iza_rx [create_bd_cell -type module -reference iza_receiver iza_rx]
  # Create instance: dac_reset, and set properties
  set dac_reset [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 dac_reset ]
  set_property -dict [list \
    CONFIG.DIN_FROM {4} \
    CONFIG.DIN_TO {4} \
  ] $dac_reset



  # Create instance: demod_frame_combiner_0, and set properties
  set block_name demod_frame_combiner
  set block_cell_name demod_frame_combiner_0
  if { [catch {set demod_frame_combiner_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $demod_frame_combiner_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: dac_output_wrapper_0, and set properties
  set block_name dac_output_wrapper
  set block_cell_name dac_output_wrapper_0
  if { [catch {set dac_output_wrapper_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $dac_output_wrapper_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: output_packetizer_v2, and set properties
  set block_name output_packetizer_v2
  set block_cell_name output_packetizer_v2
  if { [catch {set output_packetizer_v2 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $output_packetizer_v2 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: packetizer_run, and set properties
  set packetizer_run [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice:1.0 packetizer_run ]
  set_property -dict [list \
    CONFIG.DIN_FROM {5} \
    CONFIG.DIN_TO {5} \
  ] $packetizer_run


  # Create instance: dac_multitone_mixer_1, and set properties
  set block_name dac_multitone_mixer
  set block_cell_name dac_multitone_mixer_1
  if { [catch {set dac_multitone_mixer_1 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $dac_multitone_mixer_1 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: axi_dma_1, and set properties
  set axi_dma_1 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma:7.1 axi_dma_1 ]
  set_property -dict [list \
    CONFIG.c_include_mm2s_dre {0} \
    CONFIG.c_include_s2mm {0} \
    CONFIG.c_include_sg {0} \
    CONFIG.c_m_axis_mm2s_tdata_width {16} \
    CONFIG.c_micro_dma {0} \
    CONFIG.c_sg_length_width {16} \
  ] $axi_dma_1


  # Create instance: am_modulator_0, and set properties
  set block_name am_modulator
  set block_cell_name am_modulator_0
  if { [catch {set am_modulator_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $am_modulator_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: trigger_engine_0, and set properties
  set block_name trigger_engine
  set block_cell_name trigger_engine_0
  if { [catch {set trigger_engine_0 [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $trigger_engine_0 eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: system_ila_0, and set properties
  set system_ila_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:system_ila:1.1 system_ila_0 ]
  set_property -dict [list \
    CONFIG.C_DATA_DEPTH {32768} \
    CONFIG.C_MON_TYPE {NATIVE} \
    CONFIG.C_NUM_OF_PROBES {1} \
    CONFIG.C_PROBE0_TYPE {0} \
  ] $system_ila_0


  # Create interface connections
  connect_bd_intf_net -intf_net CLKin_1 [get_bd_intf_ports CLKin] [get_bd_intf_pins main_clk_wiz/CLK_IN1_D]
  connect_bd_intf_net -intf_net axi_dma_0_M_AXI_S2MM [get_bd_intf_pins axi_dma_0/M_AXI_S2MM] [get_bd_intf_pins smartconnect_0/S01_AXI]
  connect_bd_intf_net -intf_net axi_dma_1_M_AXIS_MM2S [get_bd_intf_pins axi_dma_1/M_AXIS_MM2S] [get_bd_intf_pins axis_data_fifo_0/S_AXIS]
  connect_bd_intf_net -intf_net axi_dma_1_M_AXI_MM2S [get_bd_intf_pins axi_dma_1/M_AXI_MM2S] [get_bd_intf_pins smartconnect_0/S00_AXI]
  connect_bd_intf_net -intf_net axi_smc_M00_AXI [get_bd_intf_pins axi_smc/M00_AXI] [get_bd_intf_pins AXI_register_file_1/S00_AXI]
  connect_bd_intf_net -intf_net axi_smc_M01_AXI [get_bd_intf_pins axi_smc/M01_AXI] [get_bd_intf_pins axi_gpio_0/S_AXI]
  connect_bd_intf_net -intf_net axi_smc_M02_AXI [get_bd_intf_pins axi_smc/M02_AXI] [get_bd_intf_pins axi_dma_0/S_AXI_LITE]
  connect_bd_intf_net -intf_net axi_smc_M03_AXI [get_bd_intf_pins axi_smc/M03_AXI] [get_bd_intf_pins axi_dma_1/S_AXI_LITE]
  connect_bd_intf_net -intf_net axis_data_fifo_2_M_AXIS [get_bd_intf_pins output_packetizer_v2/s_axis] [get_bd_intf_pins axis_data_fifo_2/M_AXIS]
  connect_bd_intf_net -intf_net demod_frame_combiner_0_frame [get_bd_intf_pins demod_frame_combiner_0/frame] [get_bd_intf_pins axis_data_fifo_2/S_AXIS]
  connect_bd_intf_net -intf_net output_packetizer_v2_1_m_axis [get_bd_intf_pins output_packetizer_v2/m_axis] [get_bd_intf_pins axi_dma_0/S_AXIS_S2MM]
  connect_bd_intf_net -intf_net processing_system7_0_DDR [get_bd_intf_ports DDR] [get_bd_intf_pins processing_system7_0/DDR]
  connect_bd_intf_net -intf_net processing_system7_0_FIXED_IO [get_bd_intf_ports FIXED_IO] [get_bd_intf_pins processing_system7_0/FIXED_IO]
  connect_bd_intf_net -intf_net processing_system7_0_M_AXI_GP0 [get_bd_intf_pins processing_system7_0/M_AXI_GP0] [get_bd_intf_pins axi_smc/S00_AXI]
  connect_bd_intf_net -intf_net selectio_wiz_1_diff_clk_to_pins [get_bd_intf_ports dac_diff_clk] [get_bd_intf_pins dac_clk_out/diff_clk_to_pins]
  connect_bd_intf_net -intf_net smartconnect_0_M00_AXI [get_bd_intf_pins smartconnect_0/M00_AXI] [get_bd_intf_pins processing_system7_0/S_AXI_HP0]
  connect_bd_intf_net -intf_net smartconnect_0_M01_AXI [get_bd_intf_pins smartconnect_0/M01_AXI] [get_bd_intf_pins processing_system7_0/S_AXI_HP1]

  # Create port connections
  connect_bd_net -net AXI_register_file_0_fcw  [get_bd_pins CH0_fcw/Dout] \
  [get_bd_pins iza_rx/fcw0]
  connect_bd_net -net AXI_register_file_1_ANALOG1  [get_bd_pins AXI_register_file_1/ANALOG1] \
  [get_bd_pins iza_rx/analog] \
  [get_bd_pins PGA_gain/Din]
  connect_bd_net -net AXI_register_file_1_CH0_FA5  [get_bd_pins AXI_register_file_1/CH0_FA5] \
  [get_bd_pins CH0_fcw/Din] \
  [get_bd_pins CH0_amplitude/Din]
  connect_bd_net -net AXI_register_file_1_CH_EN2  [get_bd_pins AXI_register_file_1/CH_EN2] \
  [get_bd_pins channel_mask/Din] \
  [get_bd_pins tx_en/Din]
  connect_bd_net -net AXI_register_file_1_DECIM3  [get_bd_pins AXI_register_file_1/DECIM3] \
  [get_bd_pins iza_rx/reg3]
  connect_bd_net -net AXI_register_file_1_PHASE01_9  [get_bd_pins AXI_register_file_1/PHASE01_9] \
  [get_bd_pins trigger_engine_0/t1_lo]
  connect_bd_net -net AXI_register_file_1_PHASE23_10  [get_bd_pins AXI_register_file_1/PHASE23_10] \
  [get_bd_pins trigger_engine_0/t1_hi]
  connect_bd_net -net AXI_register_file_1_PKT_CFG4  [get_bd_pins AXI_register_file_1/PKT_CFG4] \
  [get_bd_pins records_per_packet/Din]
  connect_bd_net -net AXI_register_file_1_SPARE11  [get_bd_pins AXI_register_file_1/SPARE11] \
  [get_bd_pins trigger_engine_0/w1]
  connect_bd_net -net AXI_register_file_1_SPARE12  [get_bd_pins AXI_register_file_1/SPARE12] \
  [get_bd_pins trigger_engine_0/t0_lo]
  connect_bd_net -net AXI_register_file_1_SPARE13  [get_bd_pins AXI_register_file_1/SPARE13] \
  [get_bd_pins trigger_engine_0/t0_hi]
  connect_bd_net -net AXI_register_file_1_SPARE14  [get_bd_pins AXI_register_file_1/SPARE14] \
  [get_bd_pins trigger_engine_0/w0]
  connect_bd_net -net AXI_register_file_1_SPARE15  [get_bd_pins AXI_register_file_1/SPARE15] \
  [get_bd_pins iza_rx/trigger_cmd]
  connect_bd_net [get_bd_pins iza_rx/qualified_cmd] [get_bd_pins trigger_engine_0/cmd]
  connect_bd_net -net AXI_register_file_1_SYS_CTRL0  [get_bd_pins AXI_register_file_1/SYS_CTRL0] \
  [get_bd_pins reset_manager_0/SYS_CTRL] \
  [get_bd_pins am_mod1_adc_in0/Din] \
  [get_bd_pins test_en/Din] \
  [get_bd_pins dac_reset/Din] \
  [get_bd_pins packetizer_run/Din]
  connect_bd_net -net CH0_amplitude_Dout  [get_bd_pins CH0_amplitude/Dout] \
  [get_bd_pins dac_multitone_mixer_1/amp_0]
  connect_bd_net -net CH1_amplitude_Dout  [get_bd_pins CH1_amplitude/Dout] \
  [get_bd_pins dac_multitone_mixer_1/amp_1]
  connect_bd_net -net CH1_fcw_Dout  [get_bd_pins CH1_fcw/Dout] \
  [get_bd_pins iza_rx/fcw1]
  connect_bd_net -net CH2_amplitude_Dout  [get_bd_pins CH2_amplitude/Dout] \
  [get_bd_pins dac_multitone_mixer_1/amp_2]
  connect_bd_net -net CH2_fcw_Dout  [get_bd_pins CH2_fcw/Dout] \
  [get_bd_pins iza_rx/fcw2]
  connect_bd_net -net CH3_amplitude_Dout  [get_bd_pins CH3_amplitude/Dout] \
  [get_bd_pins dac_multitone_mixer_1/amp_3]
  connect_bd_net -net CH3_fcw_Dout  [get_bd_pins CH3_fcw/Dout] \
  [get_bd_pins iza_rx/fcw3]
  connect_bd_net -net Net  [get_bd_ports adc_sdio] \
  [get_bd_pins adc_sdio_buf/IOBUF_IO_IO]
  connect_bd_net -net Net1  [get_bd_pins proc_sys_reset_0/peripheral_aresetn] \
  [get_bd_pins axi_gpio_0/s_axi_aresetn] \
  [get_bd_pins axi_dma_0/axi_resetn] \
  [get_bd_pins smartconnect_0/aresetn] \
  [get_bd_pins axi_smc/aresetn] \
  [get_bd_pins axis_data_fifo_0/s_axis_aresetn] \
  [get_bd_pins AXI_register_file_1/s00_axi_aresetn] \
  [get_bd_pins axi_dma_1/axi_resetn]
  connect_bd_net -net Net2  [get_bd_pins AXI_register_file_1/CH1_FA6] \
  [get_bd_pins CH1_fcw/Din] \
  [get_bd_pins CH1_amplitude/Din]
  connect_bd_net -net Net3  [get_bd_pins AXI_register_file_1/CH3_FA8] \
  [get_bd_pins CH3_amplitude/Din] \
  [get_bd_pins CH3_fcw/Din]
  connect_bd_net -net Net4  [get_bd_pins AXI_register_file_1/CH2_FA7] \
  [get_bd_pins CH2_amplitude/Din] \
  [get_bd_pins CH2_fcw/Din]
  connect_bd_net -net PCB_control_signals_data_out_to_pins  [get_bd_pins PCB_control_signals/data_out_to_pins] \
  [get_bd_ports PCB_control_signals]
  connect_bd_net -net PGA_gain1_Dout  [get_bd_pins dac_reset/Dout] \
  [get_bd_pins PGA_SPI/In3]
  connect_bd_net -net adc_fifo_read_0_adc_data_out  [get_bd_pins adc_fifo_read_0/adc_data_out] \
  [get_bd_pins adc_in_synthesized_in/In0] \
  [get_bd_pins system_ila_0/probe0]
  set_property HDL_ATTRIBUTE.DEBUG {true} [get_bd_nets adc_fifo_read_0_adc_data_out]
  connect_bd_net -net adc_fifo_read_0_adc_or_out  [get_bd_pins adc_fifo_read_0/adc_or_out] \
  [get_bd_pins demod_frame_combiner_0/or_flags]
  connect_bd_net -net adc_fifo_read_0_fifo_rd_en  [get_bd_pins adc_fifo_read_0/fifo_rd_en] \
  [get_bd_pins fifo_generator_0/rd_en]
  connect_bd_net -net adc_inputn_1  [get_bd_ports adc_inputn] \
  [get_bd_pins adc_lvds_capture_0/data_in_from_pins_n]
  connect_bd_net -net adc_inputp_1  [get_bd_ports adc_inputp] \
  [get_bd_pins adc_lvds_capture_0/data_in_from_pins_p]
  connect_bd_net -net adc_lvds_capture_0_clk_out  [get_bd_pins adc_lvds_capture_0/clk_out] \
  [get_bd_pins fifo_generator_0/wr_clk]
  connect_bd_net -net adc_lvds_capture_0_data_in_to_device  [get_bd_pins adc_bit_reorder_0/adc_data] \
  [get_bd_pins fifo_generator_0/din]
  connect_bd_net -net adc_lvds_capture_0_data_in_to_device1  [get_bd_pins adc_lvds_capture_0/data_in_to_device] \
  [get_bd_pins adc_bit_reorder_0/din]
  connect_bd_net -net am_modulator_0_am_out  [get_bd_pins am_modulator_0/am_out] \
  [get_bd_pins adc_in_synthesized_in/In1] \
  [get_bd_pins dac_output_wrapper_0/test_pulse_data]
  connect_bd_net -net axi_dma_0_s2mm_introut  [get_bd_pins axi_dma_0/s2mm_introut] \
  [get_bd_pins ilconcat_1/In2]
  connect_bd_net -net axi_dma_1_mm2s_introut  [get_bd_pins axi_dma_1/mm2s_introut] \
  [get_bd_pins ilconcat_1/In1]
  connect_bd_net -net axis_data_fifo_0_almost_empty  [get_bd_pins axis_data_fifo_0/almost_empty] \
  [get_bd_pins sample_hold_0/fifo_almost_empty]
  connect_bd_net -net axis_data_fifo_0_m_axis_tdata  [get_bd_pins axis_data_fifo_0/m_axis_tdata] \
  [get_bd_pins sample_hold_0/s_axis_tdata]
  connect_bd_net -net axis_data_fifo_0_m_axis_tlast  [get_bd_pins axis_data_fifo_0/m_axis_tlast] \
  [get_bd_pins sample_hold_0/s_axis_tlast]
  connect_bd_net -net axis_data_fifo_0_m_axis_tvalid  [get_bd_pins axis_data_fifo_0/m_axis_tvalid] \
  [get_bd_pins sample_hold_0/s_axis_tvalid]
  connect_bd_net -net axis_data_fifo_0_prog_empty  [get_bd_pins axis_data_fifo_0/prog_empty] \
  [get_bd_pins sample_hold_0/fifo_prog_empty]
  connect_bd_net -net channel_mask_Dout  [get_bd_pins channel_mask/Dout] \
  [get_bd_pins output_packetizer_v2/channel_mask]
  connect_bd_net -net clk_in_n_0_1  [get_bd_ports adc_clk_n] \
  [get_bd_pins adc_lvds_capture_0/clk_in_n]
  connect_bd_net -net clk_in_p_0_1  [get_bd_ports adc_clk_p] \
  [get_bd_pins adc_lvds_capture_0/clk_in_p]
  connect_bd_net -net dac_io_data_out_to_pins_n  [get_bd_pins dac_data_out/data_out_to_pins_n] \
  [get_bd_ports dac_data_n]
  connect_bd_net -net dac_io_data_out_to_pins_p  [get_bd_pins dac_data_out/data_out_to_pins_p] \
  [get_bd_ports dac_data_p]
  connect_bd_net -net dac_multitone_mixer_0_dac_out  [get_bd_pins dac_multitone_mixer_1/dac_out] \
  [get_bd_pins dac_output_wrapper_0/dds_cos]
  connect_bd_net -net dac_multitone_mixer_1_out_valid  [get_bd_pins dac_multitone_mixer_1/out_valid] \
  [get_bd_pins dac_output_wrapper_0/input_data_valid]
  connect_bd_net -net dac_output_wrapper_0_dac_out  [get_bd_pins dac_output_wrapper_0/dac_out] \
  [get_bd_pins dac_data_out/data_out_from_device]
  connect_bd_net -net dac_sdi_1  [get_bd_ports dac_sdi] \
  [get_bd_pins processing_system7_0/SPI1_MISO_I]
  connect_bd_net -net dac_sin_cos_m_axis_dout_tdata  [get_bd_pins iza_rx/cos0] \
  [get_bd_pins dac_multitone_mixer_1/cos_0] \
  [get_bd_pins am_modulator_0/cos_in]
  connect_bd_net -net fifo_generator_0_dout  [get_bd_pins fifo_generator_0/dout] \
  [get_bd_pins adc_fifo_read_0/fifo_dout]
  connect_bd_net -net fifo_generator_0_empty  [get_bd_pins fifo_generator_0/empty] \
  [get_bd_pins adc_fifo_read_0/fifo_empty]
  connect_bd_net -net fifo_generator_0_full  [get_bd_pins fifo_generator_0/full] \
  [get_bd_pins ilvector_logic_0/Op1]
  connect_bd_net -net ilconcat_1_dout  [get_bd_pins ilconcat_1/dout] \
  [get_bd_pins processing_system7_0/IRQ_F2P]
  connect_bd_net -net ilconcat_2_dout  [get_bd_pins PGA_SPI/dout] \
  [get_bd_pins PCB_control_signals/data_out_from_device]
  connect_bd_net -net ilconcat_3_dout  [get_bd_pins adc_in_synthesized_in/dout] \
  [get_bd_pins mux_0/data_in]
  connect_bd_net -net ilconstant_1_dout  [get_bd_pins const_high/dout] \
  [get_bd_pins frame_out/data_out_from_device] \
  [get_bd_pins dac_multitone_mixer_1/in_valid]
  connect_bd_net -net ilconstant_4_dout  [get_bd_pins const_low/dout] \
  [get_bd_pins frame_out/io_reset] \
  [get_bd_pins PCB_control_signals/io_reset] \
  [get_bd_pins dac_data_out/io_reset] \
  [get_bd_pins dac_clk_out/io_reset] \
  [get_bd_pins adc_lvds_capture_0/io_reset]
  connect_bd_net -net ilslice_0_Dout  [get_bd_pins ilslice_0/Dout] \
  [get_bd_pins axi_gpio_0/gpio_io_i]
  connect_bd_net -net ilslice_0_Dout1  [get_bd_pins PGA_gain/Dout] \
  [get_bd_pins PGA_SPI/In0]
  connect_bd_net -net ilslice_0_Dout2  [get_bd_pins am_mod1_adc_in0/Dout] \
  [get_bd_pins mux_0/sel]
  connect_bd_net -net ilvector_logic_0_Res  [get_bd_pins ilvector_logic_0/Res] \
  [get_bd_pins fifo_generator_0/wr_en]
  connect_bd_net -net main_clk_wiz_clk_out2  [get_bd_pins main_clk_wiz/clk_out2] \
  [get_bd_pins processing_system7_0/M_AXI_GP0_ACLK] \
  [get_bd_pins processing_system7_0/S_AXI_HP0_ACLK] \
  [get_bd_pins processing_system7_0/S_AXI_HP1_ACLK] \
  [get_bd_pins smartconnect_0/aclk1] \
  [get_bd_pins axi_dma_0/m_axi_s2mm_aclk] \
  [get_bd_pins axi_dma_0/s_axi_lite_aclk] \
  [get_bd_pins axi_smc/aclk] \
  [get_bd_pins iza_rx/ctrl_clk] \
  [get_bd_pins axi_gpio_0/s_axi_aclk] \
  [get_bd_pins timestamp_counter_1/clock] \
  [get_bd_pins smartconnect_0/aclk] \
  [get_bd_pins proc_sys_reset_0/slowest_sync_clk] \
  [get_bd_pins AXI_register_file_1/s00_axi_aclk] \
  [get_bd_pins reset_manager_0/clk_100] \
  [get_bd_pins axis_data_fifo_2/m_axis_aclk] \
  [get_bd_pins output_packetizer_v2/clk] \
  [get_bd_pins axi_dma_1/s_axi_lite_aclk] \
  [get_bd_pins axis_data_fifo_0/s_axis_aclk] \
  [get_bd_pins axi_dma_1/m_axi_mm2s_aclk] \
  [get_bd_pins trigger_engine_0/clk]
  connect_bd_net -net modulator_chain_4_dds_cos_out  [get_bd_pins iza_rx/cos1] \
  [get_bd_pins dac_multitone_mixer_1/cos_1]
  connect_bd_net -net modulator_chain_4_r_phase_out_tdata  [get_bd_pins iza_rx/polar0] \
  [get_bd_pins demod_frame_combiner_0/r_phase_out_0]
  connect_bd_net -net modulator_chain_4_r_phase_out_tdata1  [get_bd_pins iza_rx/polar1] \
  [get_bd_pins demod_frame_combiner_0/r_phase_out_1]
  connect_bd_net -net rx_frame_valid [get_bd_pins iza_rx/valid] \
  [get_bd_pins demod_frame_combiner_0/valid]
  connect_bd_net -net modulator_chain_5_dds_cos_out  [get_bd_pins iza_rx/cos3] \
  [get_bd_pins dac_multitone_mixer_1/cos_3]
  connect_bd_net -net modulator_chain_5_r_phase_out_tdata  [get_bd_pins iza_rx/polar3] \
  [get_bd_pins demod_frame_combiner_0/r_phase_out_3]
  connect_bd_net -net modulator_chain_6_dds_cos_out  [get_bd_pins iza_rx/cos2] \
  [get_bd_pins dac_multitone_mixer_1/cos_2]
  connect_bd_net -net modulator_chain_6_r_phase_out_tdata  [get_bd_pins iza_rx/polar2] \
  [get_bd_pins demod_frame_combiner_0/r_phase_out_2]
  connect_bd_net -net mux_0_data_out  [get_bd_pins mux_0/data_out] \
  [get_bd_pins demod_frame_combiner_0/adc] \
  [get_bd_pins iza_rx/adc]
  connect_bd_net [get_bd_pins demod_frame_combiner_0/overflow] [get_bd_pins iza_rx/overflow]
  connect_bd_net [get_bd_pins iza_rx/status] [get_bd_pins axi_gpio_0/gpio2_io_i] [get_bd_pins AXI_register_file_1/rx_status]
  connect_bd_net [get_bd_pins iza_rx/active_config] [get_bd_pins AXI_register_file_1/rx_config]
  connect_bd_net -net packetizer_run_Dout  [get_bd_pins packetizer_run/Dout] \
  [get_bd_pins output_packetizer_v2/run]
  connect_bd_net -net processing_system7_0_FCLK_CLK0  [get_bd_pins main_clk_wiz/clk_out1] \
  [get_bd_pins rst_ps7_0_200M/slowest_sync_clk] \
  [get_bd_pins sample_hold_0/clk] \
  [get_bd_pins PCB_control_signals/clk_in] \
  [get_bd_pins fifo_generator_0/rd_clk] \
  [get_bd_pins frame_out/clk_in] \
  [get_bd_pins dac_data_out/clk_in] \
  [get_bd_pins dac_clk_out/clk_in] \
  [get_bd_pins adc_fifo_read_0/rd_clk] \
  [get_bd_pins spi_rd_tristate_1/clk] \
  [get_bd_pins reset_manager_0/clk_200] \
  [get_bd_pins axis_data_fifo_2/s_axis_aclk] \
  [get_bd_pins demod_frame_combiner_0/clk] \
  [get_bd_pins dac_output_wrapper_0/clock] \
  [get_bd_pins dac_multitone_mixer_1/clk] \
  [get_bd_pins mux_0/clk] \
  [get_bd_pins smartconnect_0/aclk2] \
  [get_bd_pins axis_data_fifo_0/m_axis_aclk] \
  [get_bd_pins am_modulator_0/clk] \
  [get_bd_pins system_ila_0/clk] \
  [get_bd_pins iza_rx/clk]
  connect_bd_net -net processing_system7_0_FCLK_RESET0_N  [get_bd_pins processing_system7_0/FCLK_RESET0_N] \
  [get_bd_pins rst_ps7_0_200M/ext_reset_in] \
  [get_bd_pins proc_sys_reset_0/ext_reset_in]
  connect_bd_net -net processing_system7_0_SPI0_MOSI_O  [get_bd_pins processing_system7_0/SPI0_MOSI_O] \
  [get_bd_pins adc_sdio_buf/IOBUF_IO_I] \
  [get_bd_pins spi_rd_tristate_1/spi_mosi]
  connect_bd_net -net processing_system7_0_SPI0_SCLK_O  [get_bd_pins processing_system7_0/SPI0_SCLK_O] \
  [get_bd_pins PGA_SPI/In2] \
  [get_bd_pins spi_rd_tristate_1/spi_sclk]
  connect_bd_net -net processing_system7_0_SPI0_SS_O  [get_bd_pins processing_system7_0/SPI0_SS_O] \
  [get_bd_pins PGA_SPI/In1] \
  [get_bd_pins spi_rd_tristate_1/spi_csb]
  connect_bd_net -net processing_system7_0_SPI1_MOSI_O  [get_bd_pins processing_system7_0/SPI1_MOSI_O] \
  [get_bd_pins PGA_SPI/In6]
  connect_bd_net -net processing_system7_0_SPI1_SCLK_O  [get_bd_pins processing_system7_0/SPI1_SCLK_O] \
  [get_bd_pins PGA_SPI/In5]
  connect_bd_net -net processing_system7_0_SPI1_SS_O  [get_bd_pins processing_system7_0/SPI1_SS_O] \
  [get_bd_pins PGA_SPI/In4]
  connect_bd_net -net records_per_packet_Dout  [get_bd_pins records_per_packet/Dout] \
  [get_bd_pins output_packetizer_v2/records_per_packet]
  connect_bd_net -net reset_manager_0_fifo_rst  [get_bd_pins reset_manager_0/fifo_rst] \
  [get_bd_pins fifo_generator_0/rst]
  connect_bd_net -net reset_manager_0_pipe_srst_n  [get_bd_pins reset_manager_0/pipe_srst_n_200] \
  [get_bd_pins sample_hold_0/rst_n] \
  [get_bd_pins axis_data_fifo_2/s_axis_aresetn] \
  [get_bd_pins demod_frame_combiner_0/rst_n] \
  [get_bd_pins dac_multitone_mixer_1/rst_n] \
  [get_bd_pins iza_rx/resetn]
  connect_bd_net -net reset_manager_0_pipe_srst_n_100  [get_bd_pins reset_manager_0/pipe_srst_n_100] \
  [get_bd_pins timestamp_counter_1/reset_n] \
  [get_bd_pins output_packetizer_v2/rst_n] \
  [get_bd_pins trigger_engine_0/resetn]
  connect_bd_net -net rst_ps7_0_100M_peripheral_aresetn  [get_bd_pins rst_ps7_0_200M/peripheral_aresetn] \
  [get_bd_pins reset_manager_0/system_aresetn]
  connect_bd_net -net sample_hold_1_adc_data  [get_bd_pins sample_hold_0/adc_data] \
  [get_bd_pins am_modulator_0/message]
  connect_bd_net -net sample_hold_1_request_refill  [get_bd_pins sample_hold_0/request_refill] \
  [get_bd_pins ilconcat_1/In0]
  connect_bd_net -net sample_hold_1_s_axis_tready  [get_bd_pins sample_hold_0/s_axis_tready] \
  [get_bd_pins axis_data_fifo_0/m_axis_tready]
  connect_bd_net -net selectio_wiz_0_data_out_to_pins_n  [get_bd_pins frame_out/data_out_to_pins_n] \
  [get_bd_ports framen]
  connect_bd_net -net selectio_wiz_0_data_out_to_pins_p  [get_bd_pins frame_out/data_out_to_pins_p] \
  [get_bd_ports framep]
  connect_bd_net -net spi_rd_tristate_1_mosi_tri  [get_bd_pins spi_rd_tristate_1/mosi_tri] \
  [get_bd_pins adc_sdio_buf/IOBUF_IO_T]
  connect_bd_net -net test_en_Dout  [get_bd_pins test_en/Dout] \
  [get_bd_pins dac_output_wrapper_0/test_mode]
  connect_bd_net -net timestamp_counter_1_timestamp  [get_bd_pins timestamp_counter_1/timestamp] \
  [get_bd_pins output_packetizer_v2/timestamp] \
  [get_bd_pins trigger_engine_0/timestamp]
  connect_bd_net -net trigger_engine_0_status  [get_bd_pins trigger_engine_0/status] \
  [get_bd_pins ilslice_0/Din]
  connect_bd_net -net trigger_engine_0_trigger_out  [get_bd_pins trigger_engine_0/trigger_out] \
  [get_bd_ports trigger_out_0]
  connect_bd_net -net tx_en_Dout  [get_bd_pins tx_en/Dout] \
  [get_bd_pins dac_multitone_mixer_1/tx_enable]
  connect_bd_net -net util_ds_buf_0_IOBUF_IO_O  [get_bd_pins adc_sdio_buf/IOBUF_IO_O] \
  [get_bd_pins processing_system7_0/SPI0_MISO_I]

  # Create address segments
  assign_bd_address -offset 0x43C00000 -range 0x00010000 -target_address_space [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs AXI_register_file_1/S00_AXI/*] -force
  assign_bd_address -offset 0x40400000 -range 0x00010000 -target_address_space [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs axi_dma_0/S_AXI_LITE/Reg] -force
  assign_bd_address -offset 0x40410000 -range 0x00010000 -target_address_space [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs axi_dma_1/S_AXI_LITE/Reg] -force
  assign_bd_address -offset 0x41200000 -range 0x00010000 -target_address_space [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs axi_gpio_0/S_AXI/Reg] -force
  assign_bd_address -offset 0x00000000 -range 0x20000000 -target_address_space [get_bd_addr_spaces axi_dma_0/Data_S2MM] [get_bd_addr_segs processing_system7_0/S_AXI_HP0/HP0_DDR_LOWOCM] -force
  assign_bd_address -offset 0x20000000 -range 0x20000000 -target_address_space [get_bd_addr_spaces axi_dma_0/Data_S2MM] [get_bd_addr_segs processing_system7_0/S_AXI_HP1/HP1_DDR_LOWOCM] -force
  assign_bd_address -offset 0x00000000 -range 0x20000000 -target_address_space [get_bd_addr_spaces axi_dma_1/Data_MM2S] [get_bd_addr_segs processing_system7_0/S_AXI_HP0/HP0_DDR_LOWOCM] -force
  assign_bd_address -offset 0x20000000 -range 0x20000000 -target_address_space [get_bd_addr_spaces axi_dma_1/Data_MM2S] [get_bd_addr_segs processing_system7_0/S_AXI_HP1/HP1_DDR_LOWOCM] -force


  # Restore current instance
  current_bd_instance $oldCurInst

  validate_bd_design
  save_bd_design
  close_bd_design $design_name
  return ""
}
# End of cr_bd_full_design()

if {[cr_bd_full_design ""] ne ""} {error "Could not create full_design"}
set_property REGISTERED_WITH_MANAGER "1" [get_files full_design.bd ] 
set_property SYNTH_CHECKPOINT_MODE "Hierarchical" [get_files full_design.bd ] 

#call make_wrapper to create wrapper files
if { [get_property IS_LOCKED [ get_files -norecurse [list full_design.bd]] ] == 1  } {
  import_files -fileset sources_1 [list [file normalize "${origin_dir}/Vivado Project/impedance_analyzer/impedance_analyzer.gen/sources_1/bd/full_design/hdl/full_design_wrapper.v" ]]
} else {
  set wrapper_path [make_wrapper -fileset sources_1 -files [ get_files -norecurse [list full_design.bd]] -top]
  add_files -norecurse -fileset sources_1 $wrapper_path
}


set idrFlowPropertiesConstraints ""
catch {
 set idrFlowPropertiesConstraints [get_param runs.disableIDRFlowPropertyConstraints]
 set_param runs.disableIDRFlowPropertyConstraints 1
}

# Create 'synth_1' run (if not found)
if {[string equal [get_runs -quiet synth_1] ""]} {
    create_run -name synth_1 -part xc7z020clg484-2 -flow {Vivado Synthesis 2025} -strategy "Vivado Synthesis Defaults" -report_strategy {No Reports} -constrset constrs_1
} else {
  set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
  set_property flow "Vivado Synthesis 2025" [get_runs synth_1]
}
set obj [get_runs synth_1]
set_property set_report_strategy_name 1 $obj
set_property report_strategy {Vivado Synthesis Default Reports} $obj
set_property set_report_strategy_name 0 $obj
# Create 'synth_1_synth_report_utilization_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs synth_1] synth_1_synth_report_utilization_0] "" ] } {
  create_report_config -report_name synth_1_synth_report_utilization_0 -report_type report_utilization:1.0 -steps synth_design -runs synth_1
}
set obj [get_report_configs -of_objects [get_runs synth_1] synth_1_synth_report_utilization_0]
if { $obj != "" } {

}
set obj [get_runs synth_1]
set_property -name "strategy" -value "Vivado Synthesis Defaults" -objects $obj

# set the current synth run
current_run -synthesis [get_runs synth_1]

# Create 'impl_1' run (if not found)
if {[string equal [get_runs -quiet impl_1] ""]} {
    create_run -name impl_1 -part xc7z020clg484-2 -flow {Vivado Implementation 2025} -strategy "Vivado Implementation Defaults" -report_strategy {No Reports} -constrset constrs_1 -parent_run synth_1
} else {
  set_property strategy "Vivado Implementation Defaults" [get_runs impl_1]
  set_property flow "Vivado Implementation 2025" [get_runs impl_1]
}
set obj [get_runs impl_1]
set_property set_report_strategy_name 1 $obj
set_property report_strategy {Vivado Implementation Default Reports} $obj
set_property set_report_strategy_name 0 $obj
# Create 'impl_1_init_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_init_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_init_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps init_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_init_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_opt_report_drc_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_opt_report_drc_0] "" ] } {
  create_report_config -report_name impl_1_opt_report_drc_0 -report_type report_drc:1.0 -steps opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_opt_report_drc_0]
if { $obj != "" } {

}
# Create 'impl_1_opt_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_opt_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_opt_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_opt_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_power_opt_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_power_opt_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_power_opt_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps power_opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_power_opt_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_place_report_io_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_io_0] "" ] } {
  create_report_config -report_name impl_1_place_report_io_0 -report_type report_io:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_io_0]
if { $obj != "" } {

}
# Create 'impl_1_place_report_utilization_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_utilization_0] "" ] } {
  create_report_config -report_name impl_1_place_report_utilization_0 -report_type report_utilization:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_utilization_0]
if { $obj != "" } {

}
# Create 'impl_1_place_report_control_sets_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_control_sets_0] "" ] } {
  create_report_config -report_name impl_1_place_report_control_sets_0 -report_type report_control_sets:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_control_sets_0]
if { $obj != "" } {
set_property -name "options.verbose" -value "1" -objects $obj

}
# Create 'impl_1_place_report_incremental_reuse_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_incremental_reuse_0] "" ] } {
  create_report_config -report_name impl_1_place_report_incremental_reuse_0 -report_type report_incremental_reuse:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_incremental_reuse_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj

}
# Create 'impl_1_place_report_incremental_reuse_1' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_incremental_reuse_1] "" ] } {
  create_report_config -report_name impl_1_place_report_incremental_reuse_1 -report_type report_incremental_reuse:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_incremental_reuse_1]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj

}
# Create 'impl_1_place_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_place_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps place_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_place_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_post_place_power_opt_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_post_place_power_opt_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_post_place_power_opt_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps post_place_power_opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_post_place_power_opt_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_phys_opt_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_phys_opt_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_phys_opt_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps phys_opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_phys_opt_report_timing_summary_0]
if { $obj != "" } {
set_property -name "is_enabled" -value "0" -objects $obj
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_route_report_drc_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_drc_0] "" ] } {
  create_report_config -report_name impl_1_route_report_drc_0 -report_type report_drc:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_drc_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_methodology_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_methodology_0] "" ] } {
  create_report_config -report_name impl_1_route_report_methodology_0 -report_type report_methodology:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_methodology_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_power_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_power_0] "" ] } {
  create_report_config -report_name impl_1_route_report_power_0 -report_type report_power:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_power_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_route_status_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_route_status_0] "" ] } {
  create_report_config -report_name impl_1_route_report_route_status_0 -report_type report_route_status:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_route_status_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_route_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_timing_summary_0]
if { $obj != "" } {
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.routable_nets" -value "1" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj

}
# Create 'impl_1_route_report_incremental_reuse_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_incremental_reuse_0] "" ] } {
  create_report_config -report_name impl_1_route_report_incremental_reuse_0 -report_type report_incremental_reuse:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_incremental_reuse_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_clock_utilization_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_clock_utilization_0] "" ] } {
  create_report_config -report_name impl_1_route_report_clock_utilization_0 -report_type report_clock_utilization:1.0 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_clock_utilization_0]
if { $obj != "" } {

}
# Create 'impl_1_route_report_bus_skew_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_bus_skew_0] "" ] } {
  create_report_config -report_name impl_1_route_report_bus_skew_0 -report_type report_bus_skew:1.1 -steps route_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_route_report_bus_skew_0]
if { $obj != "" } {
set_property -name "options.warn_on_violation" -value "1" -objects $obj

}
# Create 'impl_1_post_route_phys_opt_report_timing_summary_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_post_route_phys_opt_report_timing_summary_0] "" ] } {
  create_report_config -report_name impl_1_post_route_phys_opt_report_timing_summary_0 -report_type report_timing_summary:1.0 -steps post_route_phys_opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_post_route_phys_opt_report_timing_summary_0]
if { $obj != "" } {
set_property -name "options.max_paths" -value "10" -objects $obj
set_property -name "options.report_unconstrained" -value "1" -objects $obj
set_property -name "options.warn_on_violation" -value "1" -objects $obj

}
# Create 'impl_1_post_route_phys_opt_report_bus_skew_0' report (if not found)
if { [ string equal [get_report_configs -of_objects [get_runs impl_1] impl_1_post_route_phys_opt_report_bus_skew_0] "" ] } {
  create_report_config -report_name impl_1_post_route_phys_opt_report_bus_skew_0 -report_type report_bus_skew:1.1 -steps post_route_phys_opt_design -runs impl_1
}
set obj [get_report_configs -of_objects [get_runs impl_1] impl_1_post_route_phys_opt_report_bus_skew_0]
if { $obj != "" } {
set_property -name "options.warn_on_violation" -value "1" -objects $obj

}
set obj [get_runs impl_1]
set_property -name "strategy" -value "Vivado Implementation Defaults" -objects $obj
set_property -name "steps.post_route_phys_opt_design.args.directive" -value "AggressiveExplore" -objects $obj
set_property -name "steps.write_bitstream.args.readback_file" -value "0" -objects $obj
set_property -name "steps.write_bitstream.args.verbose" -value "0" -objects $obj

# set the current impl run
current_run -implementation [get_runs impl_1]
catch {
 if { $idrFlowPropertiesConstraints != {} } {
   set_param runs.disableIDRFlowPropertyConstraints $idrFlowPropertiesConstraints
 }
}

puts "INFO: Project created:${_xil_proj_name_}"
# Create 'drc_1' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "drc_1" ] ] ""]} {
create_dashboard_gadget -name {drc_1} -type drc
}
set obj [get_dashboard_gadgets [ list "drc_1" ] ]
set_property -name "reports" -value "impl_1#impl_1_route_report_drc_0" -objects $obj

# Create 'methodology_1' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "methodology_1" ] ] ""]} {
create_dashboard_gadget -name {methodology_1} -type methodology
}
set obj [get_dashboard_gadgets [ list "methodology_1" ] ]
set_property -name "reports" -value "impl_1#impl_1_route_report_methodology_0" -objects $obj

# Create 'power_1' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "power_1" ] ] ""]} {
create_dashboard_gadget -name {power_1} -type power
}
set obj [get_dashboard_gadgets [ list "power_1" ] ]
set_property -name "reports" -value "impl_1#impl_1_route_report_power_0" -objects $obj

# Create 'timing_1' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "timing_1" ] ] ""]} {
create_dashboard_gadget -name {timing_1} -type timing
}
set obj [get_dashboard_gadgets [ list "timing_1" ] ]
set_property -name "reports" -value "impl_1#impl_1_route_report_timing_summary_0" -objects $obj

# Create 'utilization_1' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "utilization_1" ] ] ""]} {
create_dashboard_gadget -name {utilization_1} -type utilization
}
set obj [get_dashboard_gadgets [ list "utilization_1" ] ]
set_property -name "reports" -value "synth_1#synth_1_synth_report_utilization_0" -objects $obj
set_property -name "run.step" -value "synth_design" -objects $obj
set_property -name "run.type" -value "synthesis" -objects $obj

# Create 'utilization_2' gadget (if not found)
if {[string equal [get_dashboard_gadgets  [ list "utilization_2" ] ] ""]} {
create_dashboard_gadget -name {utilization_2} -type utilization
}
set obj [get_dashboard_gadgets [ list "utilization_2" ] ]
set_property -name "reports" -value "impl_1#impl_1_place_report_utilization_0" -objects $obj

move_dashboard_gadget -name {utilization_1} -row 0 -col 0
move_dashboard_gadget -name {power_1} -row 1 -col 0
move_dashboard_gadget -name {drc_1} -row 2 -col 0
move_dashboard_gadget -name {timing_1} -row 0 -col 1
move_dashboard_gadget -name {utilization_2} -row 1 -col 1
move_dashboard_gadget -name {methodology_1} -row 2 -col 1

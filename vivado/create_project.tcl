# Creates the Vivado project build/vivado/trixel.xpr from the files in the repository.
# Run it with 'python tools/fpga.py project', or in Vivado: Tools > Run Tcl Script.
# An existing project there is replaced. Nothing is lost, all sources live outside it.

set root [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $root build vivado]

create_project -force trixel $project_dir -part xc7a100tcsg324-1
set_property target_language VHDL [current_project]

add_files [glob [file join $root rtl *.vhd]]
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -fileset constrs_1 [file join $root constraints nexys_a7_100t.xdc]

set_property top trixel_top [current_fileset]
update_compile_order -fileset sources_1

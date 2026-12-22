# Creates the Vivado project build/vivado/trixel.xpr from the files in the repository.
# Run it with 'python tools/fpga.py project', which also converts the 3D models.
# An existing project there is replaced. Nothing is lost, all sources live outside it.

set root [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $root build vivado]

create_project -force trixel $project_dir -part xc7a100tcsg324-1
set_property target_language VHDL [current_project]

add_files [glob [file join $root rtl *.vhd]]
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -fileset constrs_1 [file join $root constraints nexys_a7_100t.xdc]

set_property top trixel_top [current_fileset]

# The model that is in the memory at power-up. A full path, because Vivado runs the
# synthesis in a folder of its own.
set model [file join $root build models cube]
if {![file exists ${model}_vertices.mem]} {
    error "${model}_vertices.mem is missing. Run: python tools/fpga.py project"
}
set_property generic "MODEL=\"$model\"" [current_fileset]

update_compile_order -fileset sources_1

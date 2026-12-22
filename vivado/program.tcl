# Loads build/trixel.bit into the board over USB, until it is switched off.
# Run it with 'python tools/fpga.py program'.

set root [file normalize [file join [file dirname [info script]] ..]]

open_hw_manager
connect_hw_server
open_hw_target
set device [lindex [get_hw_devices xc7a100t*] 0]
current_hw_device $device
set_property PROGRAM.FILE [file join $root build trixel.bit] $device
program_hw_devices $device

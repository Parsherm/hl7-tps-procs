# Load the shim, HL7 helpers and every TPS proc. Usage: source lib/load.tcl
set libDir [file dirname [file normalize [info script]]]
source [file join $libDir cloverleaf_shim.tcl]
source [file join $libDir hl7.tcl]
foreach f [lsort [glob -directory [file join $libDir .. procs] *.tcl]] { source $f }

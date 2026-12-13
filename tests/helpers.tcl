package require tcltest
namespace import ::tcltest::*
set ::root [file dirname [file dirname [file normalize [info script]]]]
if {![llength [info commands tps_run]]} { source [file join $::root lib load.tcl] }

proc sample {name} {
    set fh [open [file join $::root samples $name]]
    set text [read $fh]
    close $fh
    return $text
}

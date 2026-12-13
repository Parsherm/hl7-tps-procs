# Run every test file and exit non-zero if any test fails (used by CI).
#   tclsh tests/all.tcl
package require tcltest
tcltest::configure -singleproc 1
set dir [file dirname [file normalize [info script]]]
foreach f [lsort [glob -directory $dir *.test]] {
    puts "== [file tail $f]"
    source $f
}
set failed $::tcltest::numTests(Failed)
tcltest::cleanupTests
exit [expr {$failed > 0}]

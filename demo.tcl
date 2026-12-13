# demo.tcl - run every sample message through a TPS stack and show the result.
#
#   tclsh demo.tcl
#
# The stack mirrors a typical inbound TPS: validate first, drop test patients,
# then clean up the data the receiving system will see.

source [file join [file dirname [file normalize [info script]]] lib load.tcl]

set stack {
    {tps_require_fields  {{FIELDS {PID-3.1 PID-5.1}}}}
    {tps_kill_by_field   {{FIELD PID-5.1} {VALUES {ZZTEST TEST}}}}
    {tps_strip_segments  {{SEGMENTS {NK1 AL1}}}}
    {tps_map_codes       {{FIELD PID-8} {TABLE {MALE M FEMALE F M M F F U U}} {DEFAULT U}}}
    {tps_normalize_phone {{FIELD PID-13}}}
}

set samples [file join [file dirname [file normalize [info script]]] samples]
foreach path [lsort [glob -directory $samples *.hl7]] {
    set fh [open $path]; set msg [read $fh]; close $fh
    set r [tps_stack $stack $msg]

    puts [string repeat - 72]
    puts "[file tail $path]"
    set disp [dict get $r disposition]
    if {[dict get $r decidedBy] ne ""} {
        puts "  Disposition: $disp (by [dict get $r decidedBy])"
    } else {
        puts "  Disposition: $disp"
    }
    foreach line [dict get $r log] { puts "  log  $line" }
    if {$disp eq "CONTINUE"} {
        puts "  Segments out: [join [hl7::segmentNames [dict get $r message]] { }]"
        puts "  PID out:      [lindex [split [dict get $r message] "\r"] [lsearch [hl7::segmentNames [dict get $r message]] PID]]"
    }
}
puts [string repeat - 72]

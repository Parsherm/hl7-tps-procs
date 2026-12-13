# hl7.tcl - small helpers to read and change HL7v2 fields by address (PID-5.1).
#
# HL7v2 basics: segments are separated by carriage returns (\r), fields by |,
# components by ^, repetitions by ~. In the MSH segment the | right after "MSH"
# is itself MSH-1, so MSH field numbers are shifted by one compared with every
# other segment. These helpers handle that, so callers can always say MSH-9.
#
# Scope: standard delimiters (|^~\&), the first segment with a given name, and
# the first repetition of a field. Escape sequences are left as they are.

namespace eval hl7 {}

# Turn \r\n or \n line endings into \r, the HL7 segment separator.
proc hl7::normalize {msg} {
    return [string map [list "\r\n" "\r" "\n" "\r"] [string trim $msg]]
}

proc hl7::segmentNames {msg} {
    set names {}
    foreach seg [split [normalize $msg] "\r"] {
        lappend names [string range $seg 0 2]
    }
    return $names
}

# PID-5.2 -> {PID 5 2}; PID-3 -> {PID 3 {}}
proc hl7::parsePath {path} {
    if {![regexp {^([A-Z][A-Z0-9]{2})-([0-9]+)(?:\.([0-9]+))?$} $path -> seg field comp]} {
        error "bad HL7 path \"$path\" (expected e.g. PID-5 or PID-5.1)"
    }
    return [list $seg $field $comp]
}

# Position of field number n in [split $segment |].
# For MSH, the split list starts {MSH ^~\& ...}, so MSH-2 is at index 1.
proc hl7::fieldIndex {segName n} {
    return [expr {$segName eq "MSH" ? $n - 1 : $n}]
}

proc hl7::getField {msg path} {
    lassign [parsePath $path] segName n comp
    foreach seg [split [normalize $msg] "\r"] {
        if {[string range $seg 0 3] ne "$segName|"} { continue }
        if {$segName eq "MSH" && $n == 1} { return "|" }
        set value [lindex [split $seg |] [fieldIndex $segName $n]]
        if {$segName eq "MSH" && $n == 2} { return $value }   ;# never split the delimiters
        set value [lindex [split $value ~] 0]
        if {$comp ne ""} {
            set value [lindex [split $value ^] [expr {$comp - 1}]]
        }
        return $value
    }
    return ""
}

# Set a field or component in the first matching segment, padding with empty
# fields/components if the segment is shorter. Returns the new message.
proc hl7::setField {msg path value} {
    lassign [parsePath $path] segName n comp
    if {$segName eq "MSH" && $n <= 2} {
        error "MSH-1 and MSH-2 hold the delimiters and cannot be set"
    }
    set segments [split [normalize $msg] "\r"]
    for {set i 0} {$i < [llength $segments]} {incr i} {
        set seg [lindex $segments $i]
        if {[string range $seg 0 3] ne "$segName|"} { continue }
        set fields [split $seg |]
        set idx [fieldIndex $segName $n]
        while {[llength $fields] <= $idx} { lappend fields "" }
        if {$comp eq ""} {
            lset fields $idx $value
        } else {
            set comps [split [lindex $fields $idx] ^]
            while {[llength $comps] < $comp} { lappend comps "" }
            lset comps [expr {$comp - 1}] $value
            lset fields $idx [join $comps ^]
        }
        lset segments $i [join $fields |]
        return [join $segments "\r"]
    }
    error "segment $segName not found"
}

# Remove every segment whose name is in the list. MSH is never removed.
proc hl7::deleteSegments {msg names} {
    set kept {}
    foreach seg [split [normalize $msg] "\r"] {
        set name [string range $seg 0 2]
        if {$name eq "MSH" || $name ni $names} { lappend kept $seg }
    }
    return [join $kept "\r"]
}

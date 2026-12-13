######################################################################
# Name:        tps_strip_segments
# Purpose:     Remove segments a downstream system does not want or should not
#              receive, e.g. NK1 (next of kin) and AL1 (allergies) for a
#              system that only needs demographics. Sending only the data a
#              system needs is also good practice for protecting PHI.
# UPoC type:   tps
# Args:        MODE, MSGID, and ARGS:
#                      SEGMENTS  list of segment names to remove (MSH is never removed)
# Returns:     {CONTINUE $mh}
# Example ARGS: {SEGMENTS {NK1 AL1}}
######################################################################

proc tps_strip_segments { args } {
    keylget args MODE mode
    set dispList {}

    switch -exact -- $mode {
        start {
            if {![keylget args ARGS.SEGMENTS segs] || [llength $segs] == 0} {
                error "tps_strip_segments: ARGS must include SEGMENTS"
            }
            return ""
        }

        run {
            keylget args MSGID mh
            keylget args ARGS.SEGMENTS segs
            set msg [msgget $mh]

            set before [llength [hl7::segmentNames $msg]]
            set msg [hl7::deleteSegments $msg $segs]
            set removed [expr {$before - [llength [hl7::segmentNames $msg]]}]
            if {$removed > 0} {
                echo "Removed $removed segment(s): [join $segs {, }]"
            }

            msgset $mh $msg
            lappend dispList "CONTINUE $mh"
        }

        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_strip_segments" }
    }
    return $dispList
}

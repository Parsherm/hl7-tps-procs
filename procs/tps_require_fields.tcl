######################################################################
# Name:        tps_require_fields
# Purpose:     Send messages missing required fields to the error database
#              (ERROR disposition) instead of passing incomplete data on.
#              An analyst can review, get the source system to fix it, and
#              resend. The engine never invents missing patient data.
# UPoC type:   tps
# Args:        MODE, MSGID, and ARGS:
#                      FIELDS  list of HL7 addresses that must not be empty
# Returns:     {CONTINUE $mh} or {ERROR $mh}
# Example ARGS: {FIELDS {PID-3.1 PID-5.1 PID-7}}
######################################################################

proc tps_require_fields { args } {
    keylget args MODE mode
    set dispList {}

    switch -exact -- $mode {
        start {
            if {![keylget args ARGS.FIELDS fields] || [llength $fields] == 0} {
                error "tps_require_fields: ARGS must include FIELDS"
            }
            return ""
        }

        run {
            keylget args MSGID mh
            keylget args ARGS.FIELDS fields
            set msg [msgget $mh]

            set missing {}
            foreach f $fields {
                if {[hl7::getField $msg $f] eq ""} { lappend missing $f }
            }

            if {[llength $missing] > 0} {
                echo "Error [hl7::getField $msg MSH-10]: missing [join $missing {, }]"
                lappend dispList "ERROR $mh"
            } else {
                lappend dispList "CONTINUE $mh"
            }
        }

        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_require_fields" }
    }
    return $dispList
}

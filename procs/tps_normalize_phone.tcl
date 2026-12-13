######################################################################
# Name:        tps_normalize_phone
# Purpose:     Reformat a US phone number into one standard layout,
#              (614)555-0101, whatever the sender used (614.555.0101,
#              614-555-0101, 1 614 555 0101). Numbers that are not 10 digits
#              are left unchanged and logged for review, never guessed at.
# UPoC type:   tps
# Args:        MODE, MSGID, and ARGS:
#                      FIELD  HL7 address of the phone number (default PID-13)
# Returns:     {CONTINUE $mh}
# Example ARGS: {FIELD PID-13}
######################################################################

proc tps_normalize_phone { args } {
    keylget args MODE mode
    set dispList {}

    switch -exact -- $mode {
        start { return "" }

        run {
            keylget args MSGID mh
            set field PID-13
            keylget args ARGS.FIELD field
            set msg [msgget $mh]

            set current [hl7::getField $msg $field]
            regsub -all {[^0-9]} $current "" digits
            if {[string length $digits] == 11 && [string index $digits 0] eq "1"} {
                set digits [string range $digits 1 end]   ;# drop US country code
            }

            if {$current eq ""} {
                # nothing to do
            } elseif {[string length $digits] == 10} {
                set new "([string range $digits 0 2])[string range $digits 3 5]-[string range $digits 6 9]"
                if {$new ne $current} {
                    echo "$field: \"$current\" -> \"$new\""
                    set msg [hl7::setField $msg $field $new]
                }
            } else {
                echo "$field: \"$current\" is not a 10-digit US number; left unchanged"
            }

            msgset $mh $msg
            lappend dispList "CONTINUE $mh"
        }

        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_normalize_phone" }
    }
    return $dispList
}

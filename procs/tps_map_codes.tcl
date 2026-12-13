######################################################################
# Name:        tps_map_codes
# Purpose:     Translate a code from the sender's values to the receiver's,
#              using a lookup table. Typical use: one system sends sex as
#              "Female" while the receiver expects "F", or facility codes
#              differ between systems.
# UPoC type:   tps
# Args:        MODE, MSGID, and ARGS:
#                      FIELD    HL7 address to translate, e.g. PID-8
#                      TABLE    list of pairs: {from to from to ...} (case-insensitive)
#                      DEFAULT  optional value for codes not in the table;
#                               without it, unknown codes are left unchanged
# Returns:     {CONTINUE $mh}
# Example ARGS: {FIELD PID-8} {TABLE {MALE M FEMALE F}} {DEFAULT U}
######################################################################

proc tps_map_codes { args } {
    keylget args MODE mode
    set dispList {}

    switch -exact -- $mode {
        start {
            if {![keylget args ARGS.FIELD field] || ![keylget args ARGS.TABLE table]} {
                error "tps_map_codes: ARGS must include FIELD and TABLE"
            }
            if {[llength $table] % 2 != 0} {
                error "tps_map_codes: TABLE must be pairs of {from to}"
            }
            return ""
        }

        run {
            keylget args MSGID mh
            keylget args ARGS.FIELD field
            keylget args ARGS.TABLE table
            set hasDefault [keylget args ARGS.DEFAULT default]
            set msg [msgget $mh]

            set lookup [dict create]
            foreach {from to} $table { dict set lookup [string toupper $from] $to }

            set current [hl7::getField $msg $field]
            set key [string toupper $current]
            if {[dict exists $lookup $key]} {
                set new [dict get $lookup $key]
            } elseif {$hasDefault && $current ne ""} {
                set new $default
            } else {
                set new $current
            }

            if {$new ne $current} {
                echo "$field: \"$current\" -> \"$new\""
                msgset $mh [hl7::setField $msg $field $new]
            }
            lappend dispList "CONTINUE $mh"
        }

        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_map_codes" }
    }
    return $dispList
}

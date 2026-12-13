######################################################################
# Name:        tps_kill_by_field
# Purpose:     Drop (KILL) messages whose field matches one of a list of
#              values. Typical use: stop test patients that a source system
#              sends to production from reaching downstream systems.
# UPoC type:   tps
# Args:        tps keyedlist containing the following keys:
#              MODE    run mode ("start", "run", "time" or "shutdown")
#              MSGID   message handle
#              ARGS    user-supplied arguments:
#                      FIELD   HL7 address to check, e.g. PID-5.1
#                      VALUES  list of values that mean "kill" (case-insensitive)
# Returns:     tps disposition list: {CONTINUE $mh} or {KILL $mh}
# Example ARGS: {FIELD PID-5.1} {VALUES {ZZTEST TEST}}
######################################################################

proc tps_kill_by_field { args } {
    keylget args MODE mode                     ;# What mode are we in
    set dispList {}

    switch -exact -- $mode {
        start {
            # Fail early if the proc is configured wrong, before any message arrives
            if {![keylget args ARGS.FIELD field] || ![keylget args ARGS.VALUES values]} {
                error "tps_kill_by_field: ARGS must include FIELD and VALUES"
            }
            return ""
        }

        run {
            keylget args MSGID mh
            keylget args ARGS.FIELD field
            keylget args ARGS.VALUES values
            set msg [msgget $mh]

            set actual [string toupper [hl7::getField $msg $field]]
            set killList {}
            foreach v $values { lappend killList [string toupper $v] }

            if {$actual ne "" && $actual in $killList} {
                set ctl [hl7::getField $msg MSH-10]
                echo "Killed $ctl: $field = $actual"
                lappend dispList "KILL $mh"
            } else {
                lappend dispList "CONTINUE $mh"
            }
        }

        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_kill_by_field" }
    }
    return $dispList
}

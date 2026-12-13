# cloverleaf_shim.tcl
#
# A small stand-in for the Cloverleaf engine, so TPS procs can be written,
# run and tested the way they are on the job, without a license.
#
# What it recreates (from Cloverleaf's documented TPS conventions):
#   * keyed lists and `keylget` (from the TclX extension Cloverleaf ships with)
#   * message handles with `msgget` / `msgset`
#   * `echo` for writing to the engine log
#   * the calling convention: a proc is called as `name {args}`, where args is
#     a keyed list such as {MSGID message0} {CONTEXT sms_ib_data}
#     {ARGS {...user args...}} {MODE run} {VERSION 3.0}
#   * modes: start, run, time, shutdown
#   * the return value: a disposition list such as {{CONTINUE message0}}
#
# It is NOT Cloverleaf. It only recreates the interface a TPS proc sees.

namespace eval shim {
    variable messages      ;# handle -> message text
    array set messages {}
    variable nextHandle 0
    variable log {}        ;# lines written with echo
}

# ---------------------------------------------------------------------------
# Keyed lists: a list of {key value} pairs; values can be keyed lists too.
# Nested keys are written with dots: ARGS.FIELD
# ---------------------------------------------------------------------------

proc shim::keylFind {klist key valueVar} {
    upvar 1 $valueVar value
    set current $klist
    foreach part [split $key .] {
        set found 0
        foreach pair $current {
            if {[llength $pair] == 2 && [lindex $pair 0] eq $part} {
                set current [lindex $pair 1]
                set found 1
                break
            }
        }
        if {!$found} { return 0 }
    }
    set value $current
    return 1
}

# keylget listVar key ?retVar?
#   Without retVar: returns the value, or raises an error if the key is missing.
#   With retVar:    stores the value in retVar and returns 1, or returns 0.
# Like TclX, the first argument is the NAME of the variable holding the list.
proc keylget {listVar key args} {
    upvar 1 $listVar klist
    set found [shim::keylFind $klist $key value]
    if {[llength $args] == 0} {
        if {!$found} { error "key \"$key\" not found in keyed list" }
        return $value
    }
    if {!$found} { return 0 }
    upvar 1 [lindex $args 0] ret
    set ret $value
    return 1
}

# ---------------------------------------------------------------------------
# Message handles
# ---------------------------------------------------------------------------

proc msgcreate {text} {
    set mh "message$shim::nextHandle"
    incr shim::nextHandle
    set shim::messages($mh) $text
    return $mh
}

proc msgget {mh} {
    if {![info exists shim::messages($mh)]} { error "invalid message handle: $mh" }
    return $shim::messages($mh)
}

proc msgset {mh text} {
    if {![info exists shim::messages($mh)]} { error "invalid message handle: $mh" }
    set shim::messages($mh) $text
}

proc echo {args} {
    lappend shim::log [join $args " "]
}

# ---------------------------------------------------------------------------
# Running procs the way the engine does
# ---------------------------------------------------------------------------

# tps_run procName message ?userArgs? ?context?
# Calls the proc in start mode, then in run mode with the message, the way an
# inbound TPS is invoked. Returns a dict:
#   disposition  CONTINUE | KILL | ERROR
#   message      the message text after the proc (it may have changed it)
#   log          lines the proc wrote with echo
proc tps_run {procName message {userArgs {}} {context sms_ib_data}} {
    set shim::log {}
    $procName [list MODE start] [list CONTEXT $context] [list ARGS $userArgs] [list VERSION 3.0]

    set mh [msgcreate $message]
    set dispList [$procName [list MSGID $mh] [list CONTEXT $context] \
                    [list ARGS $userArgs] [list MODE run] [list VERSION 3.0]]

    if {[llength $dispList] != 1} {
        error "$procName returned [llength $dispList] dispositions, expected 1: $dispList"
    }
    lassign [lindex $dispList 0] disposition handle
    if {$disposition ni {CONTINUE KILL ERROR}} {
        error "$procName returned unknown disposition \"$disposition\""
    }
    if {$handle ne $mh} {
        error "$procName returned a disposition for $handle, expected $mh"
    }
    set result [dict create disposition $disposition message [msgget $mh] log $shim::log]
    unset shim::messages($mh)
    return $result
}

# tps_stack stack message
# Runs a message through a list of {procName userArgs} in order, like the
# procs configured on one TPS in a thread. Stops at the first KILL or ERROR.
# Returns the tps_run dict plus `decidedBy`: the proc that set the outcome.
proc tps_stack {stack message} {
    set log {}
    foreach entry $stack {
        lassign $entry procName userArgs
        set r [tps_run $procName $message $userArgs]
        foreach line [dict get $r log] { lappend log "$procName: $line" }
        set message [dict get $r message]
        if {[dict get $r disposition] ne "CONTINUE"} {
            return [dict create disposition [dict get $r disposition] message $message \
                        log $log decidedBy $procName]
        }
    }
    return [dict create disposition CONTINUE message $message log $log decidedBy {}]
}

# HL7 TPS Procs in Tcl

[![tests](https://github.com/Parsherm/hl7-tps-procs/actions/workflows/tests.yml/badge.svg)](https://github.com/Parsherm/hl7-tps-procs/actions/workflows/tests.yml)

A small library of Cloverleaf-style **TPS procs** written in Tcl, with a harness that runs them
the way an interface engine does and 42 automated tests.

TPS procs are the custom Tcl code that runs on each message in a Cloverleaf thread: they can
filter, fix or reject a message and return a **disposition** (`CONTINUE`, `KILL` or `ERROR`).
Cloverleaf is licensed software, so to practice writing procs the way they are written on the
job, this repo includes a small harness that recreates the interface a TPS proc sees.

> Companion to [hl7-interface-engine](https://github.com/Parsherm/hl7-interface-engine), my
> Python HL7v2 interface engine. All sample data is fictional.

## The procs

| Proc | What it does | Disposition |
| --- | --- | --- |
| `tps_require_fields` | Sends messages missing required fields (e.g. MRN) to the error database instead of passing incomplete data on | `CONTINUE` or `ERROR` |
| `tps_kill_by_field` | Drops messages whose field matches a list, e.g. test patients (`ZZTEST`) sent to production | `CONTINUE` or `KILL` |
| `tps_strip_segments` | Removes segments a receiver doesn't need, e.g. NK1 and AL1, so it only gets the PHI it needs | `CONTINUE` |
| `tps_map_codes` | Translates codes with a lookup table, e.g. sex `Female` to `F`, with an optional default | `CONTINUE` |
| `tps_normalize_phone` | Reformats US phone numbers to `(614)555-0101`; anything that isn't 10 digits is logged, never guessed | `CONTINUE` |

Every proc is configurable through `ARGS`, follows the standard template (`start`, `run`, `time`,
`shutdown` modes; an error for unknown modes), and checks its configuration in `start` mode, so
a misconfigured proc fails when the thread starts rather than when the first message arrives.

## Demo

```
tclsh demo.tcl
```

Runs every sample through a stack like a typical inbound TPS (validate, drop test patients,
then clean up):

```
ADT_A01_missing_mrn.hl7
  Disposition: ERROR (by tps_require_fields)
  log  tps_require_fields: Error MSG10004: missing PID-3.1

ADT_A01_needs_cleanup.hl7
  Disposition: CONTINUE
  log  tps_strip_segments: Removed 2 segment(s): NK1, AL1
  log  tps_map_codes: PID-8: "Female" -> "F"
  log  tps_normalize_phone: PID-13: "614.555.0101" -> "(614)555-0101"
  Segments out: MSH EVN PID PV1

ADT_A01_test_patient.hl7
  Disposition: KILL (by tps_kill_by_field)
  log  tps_kill_by_field: Killed MSG10003: PID-5.1 = ZZTEST

ADT_A08_clean.hl7
  Disposition: CONTINUE
```

## How a TPS proc looks

```tcl
proc tps_kill_by_field { args } {
    keylget args MODE mode                     ;# What mode are we in
    set dispList {}

    switch -exact -- $mode {
        start { ... check ARGS ... }
        run {
            keylget args MSGID mh              ;# message handle
            keylget args ARGS.FIELD field      ;# user arguments
            set msg [msgget $mh]               ;# read the message
            ...
            lappend dispList "KILL $mh"        ;# or "CONTINUE $mh"
        }
        time     { }
        shutdown { }
        default  { error "Unknown mode '$mode' in tps_kill_by_field" }
    }
    return $dispList
}
```

The engine calls each proc with a keyed list such as
`{MSGID message0} {CONTEXT sms_ib_data} {ARGS {...}} {MODE run} {VERSION 3.0}`.

## The harness (`lib/cloverleaf_shim.tcl`)

Recreates, from Cloverleaf's publicly documented TPS conventions:

- **Keyed lists and `keylget`** (from TclX), including nested keys like `ARGS.FIELD` and the
  optional result variable.
- **Message handles** with `msgget` / `msgset`, and `echo` for the engine log.
- **`tps_run`**: calls a proc in `start` then `run` mode and validates what it returns (exactly
  one disposition, a known disposition, for the right handle).
- **`tps_stack`**: runs several procs in order and stops at the first `KILL` or `ERROR`.

It is not Cloverleaf: it only recreates the interface a TPS proc sees, so procs written here
use the same commands and structure.

`lib/hl7.tcl` adds `hl7::getField` / `hl7::setField` by address (`PID-5.1`), handling the MSH
quirk: the `|` after `MSH` is MSH-1, so MSH numbering is shifted by one, and MSH-2 holds the
delimiters and is never split or overwritten.

## Run it

Requires Tcl 8.5 or later (`tclsh`).

- **Linux / WSL:** `sudo apt install tcl`
- **macOS:** Tcl is preinstalled, or `brew install tcl-tk`
- **Windows:** install a Tcl distribution such as Magicsplat, or use WSL

```
tclsh demo.tcl          # run the samples through the TPS stack
tclsh tests/all.tcl     # run the 42 tests
```

## Tests

42 `tcltest` tests cover the harness (keyed lists, handles, disposition checks, stacks), the HL7
helpers (MSH numbering, components, padding, segment removal) and every proc, including bad
configuration and edge cases. GitHub Actions runs them, plus the demo, on every push.

## Layout

```
lib/cloverleaf_shim.tcl   keylget, msgget/msgset, echo, tps_run, tps_stack
lib/hl7.tcl               HL7 field helpers
lib/load.tcl              loads everything
procs/                    the five TPS procs
samples/                  fictional HL7 messages
tests/                    tcltest suites and all.tcl runner
demo.tcl                  runs samples through a TPS stack
```

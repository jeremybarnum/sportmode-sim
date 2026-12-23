#!/bin/sh
# H3 — As H1, with the bolus's record unreadable. The driver says the history is not complete, the other
# doses are read, and Loop books the missing bolus as an estimate, which the watch's records replace.
TEST=H3
. "$SPORTMODE_SIM/tests/lib.sh"
set -u
. "$(dirname "$0")/lib-history.sh"

say "$TEST — a record of the patch's that cannot be read (${FAULT:=badCrc})"
sim glucose 110
reset

say "Start on the watch, one loop cycle"
start=$(now); since=$(date +%s)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 400
wait_for phone "$start" 'until the watch took over' 30

say "Phone out of reach; 0.5 U bolus on the watch; its record made unreadable"
sim phone away
watch_bolus 0.5
bolus=$(bolus_record)
record_fault "$bolus" "$FAULT"
say "record $bolus is unreadable; the newest is $(newest_record)"

say "Watch off; phone back; Take Back"
sim watch off
sim phone back
sleep 5
tb=$(now)
take_back
wait_for phone "$tb" 'take-back check: delivered' 90
logged_within phone "$tb" 'estimate booked' 30 || true
expect_oslog "$tb" "[history] not complete: record $bolus" "the driver says which record is missing"
expect_residual phone "$tb" 'take-back check: delivered' 0.3 0.7 "the check finds the missing bolus"
expect_count phone "$tb" 'estimate booked' 1 "it is booked once"

say "Watch back on: its records come home"
on=$(now)
sim watch on
wait_for watch "$on" 'resumed loan' 120
wait_for phone "$on" 'estimate retired' 400
r=$(now)
wait_reading "$r" 400
wait_for phone "$r" 'this phone.s insulin check' $PHONE_TOTAL_WAIT
expect_clean phone "$r" 'this phone.s insulin check' "the next reading finds nothing missing or double"
expect_same_doses "$since" "each dose is in the phone's store once"
verdict

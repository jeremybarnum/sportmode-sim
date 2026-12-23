#!/bin/sh
# H1 — A take-back with the watch gone, on a patch that keeps its own history. The phone has none of the
# watch's records of a bolus and its temp basals: it reads them from the patch, each once with its time and
# amount, and books no estimate. The watch comes back with its own records of them: nothing is counted twice.
# RUNNING=<minutes>: the watch goes off that long before the take-back, so its last temp basal has delivered
# something and still runs: the patch has no record of it yet, only its status.
TEST=H1
. "$SPORTMODE_SIM/tests/lib.sh"
set -u
. "$(dirname "$0")/lib-history.sh"

say "$TEST — the watch's doses read from the patch"
sim glucose "${GLUCOSE:-125}"
reset

say "Start on the watch, one loop cycle"
start=$(now); since=$(date +%s)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 400
wait_for phone "$start" 'until the watch took over' 30

say "Phone out of reach; 0.5 U bolus on the watch, then two more of its cycles"
sim phone away
away=$(now)
watch_bolus 0.5
bolus=$(bolus_record)
wait_for watch "$away" 'cycle computed,' 700 2

say "Watch off; phone back; Take Back"
sim watch off
[ "${RUNNING:-0}" = 0 ] || { say "nobody at the patch for $RUNNING minutes; the watch's last temp basal runs on"; sleep $((RUNNING * 60)); }
sim phone back
sleep 5
tb=$(now)
take_back
wait_for phone "$tb" 'take-back check: delivered' 90
sleep 5
say "Checks, the watch still off"
expect_oslog "$tb" '[history] records' "the driver read the patch's history"
expect_clean phone "$tb" 'take-back check: delivered' "the doses explain the delivered total"
expect_none phone "$tb" 'estimate booked' "no estimate booked"
expect_same_doses "$since" "each dose of the loan is in the phone's store once"

say "The phone's next reading, then the watch back on: its records come home"
r=$(now)
wait_reading "$r" 400
wait_for phone "$r" 'this phone.s insulin check' $PHONE_TOTAL_WAIT
on=$(now)
sim watch on
wait_for watch "$on" 'resumed loan' 120
wait_for watch "$on" 'phone took the pod back|stood aside' 300
logged_within phone "$on" 'records saved' 120 || say "the phone logged no save of the watch's records"
wait_reading "$(now)" 400
sleep 20
say "Checks, the watch back"
expect_clean phone "$r" 'this phone.s insulin check' "the phone's checks stay within the band"
expect_none phone "$tb" 'estimate booked' "still no estimate"
expect_same_doses "$since" "each dose is still there once"
verdict

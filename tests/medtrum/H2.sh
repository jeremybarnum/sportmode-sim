#!/bin/sh
# H2 — Take Back with the watch gone while the patch is still giving the watch's bolus. The patch says a
# bolus runs but not when it began, so it is no dose yet: the take-back is refused while it runs. Once it has
# finished the take-back goes through, and the bolus is read from its record, once and whole.
TEST=H2
. "$SPORTMODE_SIM/tests/lib.sh"
set -u
. "$(dirname "$0")/lib-history.sh"

say "$TEST — the watch gone in the middle of its bolus"
sim glucose "${GLUCOSE:-110}"
reset

say "Start on the watch, one loop cycle"
start=$(now); since=$(date +%s)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 400
wait_for phone "$start" 'until the watch took over' 30

say "Phone out of reach; ${UNITS:=3} U bolus on the watch, the watch off while it runs"
sim phone away
b=$(watch_bolus_start "$UNITS")
sim watch off
sim phone back
sleep 5

say "Take Back during the bolus"
tb=$(now)
take_back
sleep 25
dismiss_alert
lines phone "$tb" 'take-back|bolus|estimate' | cut -c1-200

say "wait for the bolus to finish, then Take Back again"
wait_reading "$(now)" 400
sleep $(awk -v u="$UNITS" 'BEGIN { printf "%d", u * 40 }')
tb2=$(now)
if [ -z "$(lines phone "$tb" 'take-back check: delivered')" ]; then
	take_back
	wait_for phone "$tb2" 'take-back check: delivered' 90
fi
sleep 5
say "Checks, the watch still off"
expect_oslog "$tb" 'a bolus of another controller' "the driver saw the watch's bolus running"
expect_none_between phone "$tb" "$tb2" 'take-back check: delivered' "the pod was not taken during the bolus"
expect_clean phone "$tb2" 'take-back check: delivered' "the doses explain the delivered total"
expect_none phone "$tb" 'estimate booked' "no estimate booked"
expect_same_doses "$since" "each dose is in the phone's store once"

say "Watch back on: its records come home"
on=$(now)
sim watch on
wait_for watch "$on" 'resumed loan' 120
wait_for watch "$on" 'phone took the pod back|stood aside' 300
wait_reading "$(now)" 400
sleep 20
say "Checks, the watch back"
expect_none phone "$tb" 'estimate booked' "still no estimate"
expect_same_doses "$since" "each dose is still there once"
verdict

#!/bin/sh
# T37 — A take-back whose missing records arrive just before the pod is read. The phone comes back in
# reach of the pod before its link to the watch is back, and the looper taps Take Back at once. The link
# comes back as the phone tells the watch to stop: the watch answers with the records it holds, and the
# phone saves them before it has read the pod. The insulin must be on the books once, not again as an
# estimate. As on a device, the pod takes a few seconds to answer after the tap (GAP; 0: at once).
TEST=T37
. "$(dirname "$0")/lib.sh"
set -u
GAP=${GAP:-4}
trap '"$SIM" glucose sine 120 50 >/dev/null 2>&1; "$SIM" link up >/dev/null 2>&1; "$SIM" phone back >/dev/null 2>&1' EXIT

pod_delivered() { curl -s -m 3 "localhost$POD_API/status" | sed -n 's/.*"delivered":\([0-9.]*\).*/\1/p'; }

# The boluses in the phone's dose store that started since an epoch second, estimates included: the store
# insulin on board is computed from. One line each, then the total.
stored_boluses() { # since
	local id g db
	id=$("$SIM" bundle phone)
	for g in $(xcrun simctl get_app_container "$PHONE_SIM_ID" "$id" groups | awk '{print $2}'); do
		[ -f "$g/com.loopkit.LoopKit/Model.sqlite" ] && db=$g/com.loopkit.LoopKit/Model.sqlite
	done
	sqlite3 -separator ' ' "file:$db?mode=ro" "select time(ZSTARTDATE + 978307200, 'unixepoch', 'localtime'),
		printf('%.2f', coalesce(ZDELIVEREDUNITS, ZPROGRAMMEDUNITS)) || ' U',
		case when ZSYNCIDENTIFIER like 'LOAN-AUDIT-GAP%' then 'estimate' else 'record' end
		from ZCACHEDINSULINDELIVERYOBJECT where ZPROGRAMMEDUNITS is not null and ZPROGRAMMEDTEMPBASALRATE is null
		and ZREASON = 2 and ZDELETEDAT is null and ZSTARTDATE + 978307200 >= $1 order by ZSTARTDATE"
}

say "$TEST — take-back as the watch's records come home (the pod answers after ${GAP} s)"
# A steady reading, so no automatic bolus blocks the Start or joins the totals.
sim glucose 110
reset

say "Start on the watch, one loop cycle"
start=$(now)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 400
wait_for phone "$start" 'until the watch took over' 30

say "Phone out of reach; 0.5 U bolus on the watch"
sim phone away
sleep 2
before=$(pod_delivered); since=$(date +%s)
watch_bolus 0.5
say "the pod delivered $before U before the bolus, $(pod_delivered) U after it"

say "The phone back in reach of the pod, not yet of the watch; Take Back"
sim link down
sim phone back
sleep 5
python3 "$(dirname "$0")/after-the-stop.py" "$("$SIM" applog phone)" "${MUX_API#:}" "$("$SIM" bundle phone)" "$SIM" "$GAP" >"$RUN/after-the-stop.txt" &
tb=$(now)
take_back
wait $! || abort "$(cat "$RUN/after-the-stop.txt")"
say "$(cat "$RUN/after-the-stop.txt")"
wait_for phone "$tb" 'take-back check: delivered' 60
wait_for watch "$tb" 'loan closed' 120
sleep 10

say "What the phone did"
lines phone "$tb" 'take-back|records saved|estimate|insulin after|insulin warning|back in control' | cut -c1-190
say "The boluses in the phone's dose store since the loan's bolus:"
stored_boluses "$since"
total=$(stored_boluses "$since" | awk '{ s += $2 } END { printf "%.2f", s }')
after=$(pod_delivered)
say "stored: $total U; the pod delivered $(awk -v a="$after" -v b="$before" 'BEGIN { printf "%.2f", a - b }') U, basal included"

say "Checks"
check=$(lines phone "$tb" 'take-back check: delivered' | head -1)
# The arrival tested for: records saved after the stop, with a bolus among them, and before the check.
saved=$(lines phone "$tb" 'records saved' | awk -v c="${check%% *}" '$1 < c' | tail -1)
stop=$(lines phone "$tb" 'telling the watch to stop' | head -1)
n=$(lines phone "$tb" 'records saved' | awk -v s="${stop%% *}" -v c="${check%% *}" '$1 > s && $1 < c' | wc -l | tr -d ' ')
if [ "$n" -ge 2 ]; then pass "the watch's records were saved between the stop and the check" "$saved"
else fail "the watch's records were saved between the stop and the check (timing not met: run again)" "${saved:-none}"; fi
expect_clean phone "$tb" 'take-back check: delivered' "the check counts the records that had arrived"
expect_none phone "$tb" 'estimate booked' "nothing booked again as an estimate"
if awk -v t="$total" 'BEGIN { exit !(t > 0.4 && t < 0.6) }'; then pass "the phone's store holds the 0.5 U bolus once" "$total U"
else fail "the phone's store holds the 0.5 U bolus once" "$total U"; fi
verdict

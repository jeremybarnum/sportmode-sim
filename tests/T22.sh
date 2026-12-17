#!/bin/sh
# T22 — Start, End and Take Back during a bolus. Nobody takes the pod while it is giving a bolus:
# each is refused with the seconds left, and goes through once the bolus has finished. (b2): an End
# moments after a watch bolus is sent, before the pod accepts it, is refused too. A 2 U bolus takes
# the simulated pod about 80 s (0.05 U every 2 s), as a DASH pod; for (b2) the pod is made to hold
# the bolus command 3 s before accepting it (under the 5 s the watch waits for a reply). (b3): a watch
# bolus asked for while an End's hand-back waits for the phone's answer (the link made 3 s slow each
# way) is refused, "Bolus Not Sent", and the End completes (ruled 2026-10-21).
TEST=T22
. "$(dirname "$0")/lib.sh"
set -u

say "$TEST — Start, End and Take Back during a bolus"
reset

say "(a) 2 U bolus on the phone; Start on the watch while it is being given"
pb=$(now)
phone_bolus 2
sleep 8
a=$(tap_start)
sleep 12
say "wait for the phone's bolus to finish, then Start again"
sleep 75
a2=$(now)
start_loan "$a2"

say "(b) in the loan: 2 U bolus on the watch; End while it is being given"
b=$(watch_bolus_start 2)
sleep 5
watch_main
ui watch tap End
sleep 12
say "wait for the watch's bolus to finish, then End again"
sleep 75
b2=$(now)
watch_main
ui watch tap End
wait_for watch "$b2" 'loan closed' 180
wait_for phone "$b2" 'temp cancelled' 60
sleep 5

say "a new loan; (b2) End within seconds of sending a watch bolus, before the pod accepts it"
c0=$(now)
start_loan "$c0"
# A real pod takes seconds to accept a bolus; the simulated one answers at once unless held.
sim pod slow 3
b3=$(now)
watch_bolus_send 2
watch_main
te=$(now)
ui watch tap End
sleep 8
say "wait for the bolus to be accepted and given"
wait_for watch "$b3" 'manual bolus .* accepted by the pod' 60 >/dev/null
sleep 85

say "(c) in the same loan: 2 U bolus on the watch; Take Back on the phone while it is being given"
c=$(watch_bolus_start 2)
sleep 5
tb=$(now)
take_back
sleep 12
dismiss_alert
say "wait for the watch's bolus to finish, then Take Back again"
sleep 75
tb2=$(now)
take_back
wait_for watch "$tb2" 'loan closed' 120

say "a new loan; (b3) End, then a watch bolus asked for while the hand-back waits for the phone's answer"
# Each live message arrives 3 s late, so the phone's acknowledgement reaches the watch about 7 s
# after the End: the bolus is asked for in between, and the watch must refuse it.
d0=$(now)
dl=$(start_loan "$d0"); echo "$dl"
did=$(echo "$dl" | sed -n 's/.*loan \([0-9]*\) active.*/\1/p')
# The phone acknowledges the takeover's records within a second of the loan starting. One still on
# its way when End is tapped counts as the phone's answer and ends the wait early (12-14: the End came
# 2.6 s after the takeover, the slowed acknowledgement after it): let it arrive before slowing the link.
wait_for phone "$d0" "e$did records saved in [0-9]+ ms; acknowledged up to" 30 >/dev/null
sleep 3
sim link slow 3
watch_main
td=$(now)
ui watch tap End
# The bolus taps as fast as they go; the refusal may come at any step, so none of them ends the test.
watch_page 1
for step in "tap $WATCH_BOLUS" "tap +" "tap +" "tap +" "tap +" "tap Bolus" "double Turn Digital"; do
	"$UI" watch $step >/dev/null 2>&1 || true
done
sleep 20
sim link normal
wait_for watch "$td" 'loan closed' 120
wait_for phone "$td" 'back in control of the pod' 120
watch_close_sheets
# The Simulator writes its notification store a while after the notification shows: wait for it.
# Counted by creation time: a "Bolus Not Sent" from an earlier run is replaced, not added to.
for i in $(seq 15); do
	not_sent=$(python3 "$root/tests/notifications.py" "$WATCH_SIM_ID" --since "$td" delivered | grep -c "	Bolus Not Sent	" || true)
	[ "$not_sent" -gt 0 ] && break
	sleep 2
done

say "Checks"
expect phone "$a" 'refused the watch.s Start: A bolus is still being given' "(a) Start refused while the phone's bolus is being given"
expect_none_between phone "$a" "$a2" 'lending the pod to the watch' "(a) nothing released by the refused Start"
# The screens' gate, logged on change: after the refusal the last word before the next Start is "not live".
gate=$(lines watch "$a" 'stock pages ' | awk -v t="$a2" '$1 < t' | tail -1)
echo "$gate" | grep -q 'no loan is live' && pass "(a) after the refused Start the screens do not act as if a loan were live" "$gate" \
	|| fail "(a) after the refused Start the screens do not act as if a loan were live" "${gate:-no gate line since $a}"
expect watch "$a2" 'loan [0-9]+ active' "(a) the Start after the bolus went through"
expect watch "$b" 'hand-back refused( at the tap)?: a bolus is being given' "(b) End refused while the watch's bolus is being given"
expect_none_between phone "$b" "$b2" 'offer RX' "(b) no hand-back offer reached the phone during the bolus"
expect watch "$b2" 'loan closed' "(b) the End after the bolus handed back"
# Compared to the millisecond in the watch's own log: a fast pump accepts within the second of the End.
acc=$(lines watch "$b3" 'manual bolus .* accepted by the pod' | head -1 | cut -c1-12)
tend=$(lines watch "$te" 'hand-back (refused|requested)' | head -1 | cut -c1-12)
if [ -n "$acc" ] && [ -n "$tend" ] && [ "$tend" \< "$acc" ]; then pass "(b2) the End came before the pod accepted the bolus (End $tend, accepted $acc)" ""
else fail "(b2) the End came before the pod accepted the bolus (End ${tend:-not seen}, accepted ${acc:-never})" ""; fi
expect watch "$te" 'hand-back refused at the tap: a bolus is being given, ending when the pod has it' "(b2) End refused while the bolus was sent but not yet accepted"
expect_none_between watch "$te" "$c" 'hand-back requested' "(b2) no hand-back started"
expect_none_between phone "$te" "$c" 'offer RX' "(b2) no hand-back offer reached the phone"
expect phone "$tb" 'take-back refused: the pod is giving the watch.s bolus' "(c) Take Back refused while the watch's bolus is being given"
expect_none_between watch "$tb" "$tb2" 'phone took the pod back' "(c) the loan continued during the bolus (no phone took the pod back)"
expect watch "$tb2" 'phone took the pod back' "(c) the Take Back after the bolus took the pod"
expect watch "$td" 'bolus of .* refused: an End is waiting' "(b3) the bolus asked for while the End waited was refused"
expect_none watch "$td" 'enacting manual bolus' "(b3) no bolus sent to the pod"
[ "$not_sent" -gt 0 ] && pass "(b3) the watch said \"Bolus Not Sent\"" "" || fail "(b3) the watch said \"Bolus Not Sent\"" "no new such notification"
expect watch "$td" 'dosing stopped; finishing the hand-back' "(b3) the End went on: the dosing stopped; finishing the hand-backd"
expect watch "$td" 'loan closed' "(b3) the End completed"
expect phone "$td" 'back in control of the pod' "(b3) the phone took the pod back"
expect_clean phone "$td" 'hand-back check:' "(b3) the phone's audit"
verdict

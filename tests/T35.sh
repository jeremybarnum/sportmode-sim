#!/bin/sh
# T35 — After the watch deactivates a faulted pod, a second Start is refused (no pod on the phone),
# and the phone holds its pod driver again: not "Pod on Watch", commands not refused.
# (Bench 12-08, build 1374: the phone granted the second Start with no pod, the watch failed after the
# grant expired, and the phone stayed let go.) Uses up the rig's pod: back up first, restore after.
TEST=T35
. "$(dirname "$0")/lib.sh"
set -u
SHOTS=${SHOTS:-$RUN/shots-T35-$(date +%H%M%S)}; mkdir -p "$SHOTS"
shot() { xcrun simctl io "$SIMS_WATCH" screenshot "$SHOTS/$1.png" >/dev/null 2>&1 && say "screenshot $1"; }
api=${POD_API:-:8089}

say "$TEST — a Start after the watch deactivated the pod"
reset
start=$(now)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 600 1
fault=$(now)
curl -s -m 3 -X POST "localhost$api/command" -d '{"command":"setFault","value":64}' >/dev/null || abort "pod simulator did not take setFault"
wait_for watch "$fault" 'alert Omni.Fault Event Code .* issued' 900
dismiss_watch_alert
"$UI" watch systree >/dev/null 2>&1
grep -q "Deactivate Pod" "$SPORTMODE_UI/watch.systree" && { "$UI" watch sys 0 Dismiss >/dev/null 2>&1; sleep 2; }
watch_main; sleep 2
tap=$(now)
ui watch tap "Deactivate Pod"
wait_for watch "$tap" 'loan closed' 180
wait_for phone "$tap" "the watch's report has no (pod|device)" 60
sleep 5

say "Before any tap: the watch greys Start and says why"
watch_main; sleep 3
shot 00-before-tap
"$UI" watch tree >/dev/null 2>&1; cp "$SPORTMODE_UI/watch.tree" "$SHOTS/before-tap.tree" 2>/dev/null
if grep -Eq "No (pod|Omnipod DASH) on the iPhone" "$SPORTMODE_UI/watch.tree"; then pass "the note shows before a tap" "No pod on the iPhone"; else fail "the note shows before a tap" "no note on the main screen"; fi

say "Start again, with no pod on the phone"
again=$(now)
tap_start >/dev/null
wait_for watch "$again" 'phone denied the loan|Start refused' 60
sleep 3
shot 01-start-refused

say "Checks"
expect phone "$again" "refused the watch's Start: No (pod|Omnipod DASH)" "the phone refused the Start: no pod"
expect_none phone "$again" 'lending the pod to the watch' "nothing was lent"
expect watch "$again" 'phone denied the loan: No (pod|Omnipod DASH)|Start refused: .*No (pod|Omnipod DASH)' "the watch got the reason"
expect_none phone "$tap" 'still let go while this phone holds the pod' "the phone was never left let go"
say "screenshots in $SHOTS"
verdict

#!/bin/sh
# T34 — A pod fault during a loan, ended from the watch's main screen. The watch learns of the fault,
# raises the pod's alert, and shows the pod driver's own Deactivate Pod on its main screen without a
# tap (LoopKit's PumpManagerWatchUI). Tapping it deactivates the pod and the loan ends with no pod.
# NOTE: this uses up the rig's pod. Back the rig up first, or pair a new pod after.
# Options: NOTAP=1 stops after the screenshots (no deactivation); BODYTAP=1 first taps the body of the
# fault notification (the app should open on the main screen with the control on show).
TEST=T34
. "$(dirname "$0")/lib.sh"
set -u
SHOTS=${SHOTS:-$RUN/shots-T34-$(date +%H%M%S)}; mkdir -p "$SHOTS"
shot() { xcrun simctl io "$SIMS_WATCH" screenshot "$SHOTS/$1.png" >/dev/null 2>&1 && say "screenshot $1"; }
api=${POD_API:-:8089}

say "$TEST — pod fault during a loan; Deactivate Pod from the watch's main screen"
reset

say "Start on the watch"
start=$(now)
start_loan "$start"
wait_for watch "$start" 'cycle computed,' 600 1
shot 01-loan-running

if [ "${BG:-0}" = 1 ]; then
	say "Send the watch app to the background (another app in front), as on a lowered wrist"
	xcrun simctl launch "$SIMS_WATCH" com.apple.NanoCalculator.watchkitapp >/dev/null 2>&1
	sleep 3
fi
say "Fault the pod (0x40)"
fault=$(now)
curl -s -m 3 -X POST "localhost$api/command" -d '{"command":"setFault","value":64}' >/dev/null || abort "pod simulator did not take setFault"
say "Waiting for the watch to raise the pod's fault alert"
wait_for watch "$fault" 'alert Omni.Fault Event Code .* issued' 900
say "Waiting up to 90 s for the fault notification over the app"
i=0; while [ $i -lt 45 ]; do "$UI" watch systree >/dev/null 2>&1; grep -q "Critical Pod Fault\|Pod Error" "$SPORTMODE_UI/watch.systree" && break; sleep 2; i=$((i + 1)); done
shot 02-fault-notification
cp "$SPORTMODE_UI/watch.systree" "$SHOTS/notification.systree" 2>/dev/null
if [ "${BODYTAP:-0}" = 1 ]; then
	body=$(grep -o "label: 'Critical Pod Fault[^']*'" "$SHOTS/notification.systree" | head -1 | sed "s/label: '//; s/'$//")
	say "Tap the body of the fault notification: $body"
	if [ -n "$body" ] && "$UI" watch sys 3 "$body" >/dev/null 2>&1; then pass "notification body tapped" "$body"; else fail "notification body tapped" "no notification body on screen"; fi
	sleep 4
	shot 03-after-body-tap
else
	dismiss_watch_alert
fi
"$UI" watch systree >/dev/null 2>&1
grep -q "Deactivate Pod" "$SPORTMODE_UI/watch.systree" && { say "a notification is still over the app: dismissing it"; "$UI" watch sys 0 Dismiss >/dev/null 2>&1; sleep 2; }
watch_main
sleep 2
shot 04-main-screen-with-control
"$UI" watch tree >/dev/null 2>&1; cp "$SPORTMODE_UI/watch.tree" "$SHOTS/main-screen.tree" 2>/dev/null
if [ "${NOTAP:-0}" = 1 ]; then verdict; exit $failed; fi

say "Tap Deactivate Pod on the main screen"
tap=$(now)
# A tap right after the page redraws can be swallowed (12-08 run): tap again while the button is still
# there (the view swaps it for "Deactivating…" once the deactivation starts).
for i in 1 2 3; do
	ui watch tap "Deactivate Pod"
	sleep 1
	shows watch "Deactivate Pod" || break
	say "the Deactivate Pod tap was not taken; tapping again"
done
shot 05-deactivating
wait_for watch "$tap" 'loan closed' 180
sleep 2
shot 06-after-deactivation

say "Checks"
expect watch "$fault" 'own controls are on the main screen' "the watch shows the pod's own controls on the main screen"
expect_none watch "$tap" 'deactivatePod chosen on the watch, passed to its manager' "the deactivation came from the main screen control, not a notification button"
expect_none watch "$fault" 'Tap for options' "no tap needed to reach Deactivate Pod"
expect watch "$tap" 'hand-back requested|beginHandback|podDeactivated|pod is deactivated|deactivated' "the watch saw the pod deactivated"
expect watch "$tap" 'loan closed' "the loan closed"
expect phone "$tap" "pump state brought up to date from the watch|the watch's report has no (pod|device)" "the phone took the watch's report (no pod)"
pod_lines "$tap" 'deactivat' >/dev/null && pass "pod simulator deactivated" "$(pod_lines "$tap" 'deactivat' | head -1)" || fail "pod simulator deactivated" "no deactivation in the pod log"
say "screenshots in $SHOTS"
verdict

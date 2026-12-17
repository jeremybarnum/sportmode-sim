#!/bin/sh
# T36 — Two loans in one run of the watch app: the second takeover reaches the pod as the first did.
# CoreBluetooth keeps a restore identifier for the central made with it while that central lives; a
# second central made with the same identifier meanwhile is refused (it reads unsupported and never
# powers on). The rig's Bluetooth stand-in keeps the same rule (impossible-patches/0002), so this test
# fails when the first loan's central is still alive at the second loan. On the watch 12-16 a Medtrum
# driver that made a central per driver kept its old one alive 8+ minutes and lost the pump at every
# later loan; in the Simulator the same driver frees it within seconds, so this test passes on it too.
TEST=T36
. "$(dirname "$0")/lib.sh"
set -u

# The watch's system log since a time: the lines containing a text (the stand-in logs there).
watch_oslog() { # since text
	xcrun simctl spawn "$WATCH_SIM_ID" log show --start "$(date +%F) $1" --style compact \
		--predicate "eventMessage CONTAINS \"$2\"" 2>/dev/null | grep -v '^Timestamp\|^ *Ty\|log run noninteractively'
}
watch_pid() { pgrep -f "$WATCH_SIM_ID.*/WatchApp.app/(WatchApp|PlugIns/WatchApp Extension)" | head -1; }
REFUSED="a second central with restore identifier"

say "$TEST — two loans in one run of the watch app"
reset

say "The watch app relaunched, so its run starts with no pod driver"
r=$(now)
"$SIM" quit watch >/dev/null 2>&1
sleep 2
"$SIM" launch watch >/dev/null || abort "the watch app did not relaunch"
# The launch returns before the process shows, and a launch can leave the app without the Bluetooth
# stand-in: wait for it, and launch once more if it runs without.
for i in 1 2 3 4 5 6 7 8 9 10; do running watch && break; sleep 1; done
running watch || { say "the watch app runs without the Bluetooth stand-in: launching it again"; "$SIM" launch watch >/dev/null; sleep 5; }
running watch || abort "the watch app does not run with the Bluetooth stand-in"
drivers
pid=$(watch_pid)

say "(1) Start on the watch, a loop cycle, End on the watch"
s1=$(now)
start_loan "$s1"
wait_for watch "$s1" 'cycle computed,' 720
watch_main
e1=$(now)
ui watch tap End
wait_for watch "$e1" 'loan closed' 120
wait_for phone "$e1" 'hand-back check:' 60

say "(2) Start again in the same run, a loop cycle; the phone takes the pod back"
s2=$(tap_start)
if ! logged_within watch "$s2" 'loan [0-9]+ active' 90; then
	refused=$(watch_oslog "$r" "$REFUSED" | head -1)
	abort "(2) the watch did not take the pod again${refused:+; the stand-in: $(echo "$refused" | cut -c1-200)}"
fi
wait_for watch "$s2" 'cycle computed,' 720
t2=$(now)
take_back
wait_for watch "$t2" 'loan closed' 120

say "Checks"
now_pid=$(watch_pid)
[ "$now_pid" = "$pid" ] && pass "one run of the watch app" "pid $pid" || fail "one run of the watch app" "pid $pid at the start, ${now_pid:-none} now"
expect watch "$s1" 'loan [0-9]+ active' "(1) the watch took the pod"
expect watch "$s2" 'loan [0-9]+ active' "(2) the watch took the pod again"
expect watch "$s2" 'cycle computed,' "(2) the watch looped with the pod"
expect_none watch "$s1" 'takeover failed' "no takeover failed"
expect_clean phone "$e1" 'hand-back check:' "(1) the hand-back's check"
claims=$(watch_oslog "$r" "given to a new central")
[ -n "$claims" ] && pass "the stand-in keeps the restore identifier rule" "$(echo "$claims" | wc -l | tr -d ' ') central(s) made with one" \
	|| fail "the stand-in keeps the restore identifier rule" "no claim line in the watch's system log: a stand-in without impossible-patches/0002?"
echo "$claims" | sed 's/.*ImpossiBLE: /        /' | cut -c1-140
refused=$(watch_oslog "$r" "$REFUSED" | head -1)
[ -z "$refused" ] && pass "no central refused for its restore identifier" "none in the watch's system log" \
	|| fail "no central refused for its restore identifier" "$refused"
verdict

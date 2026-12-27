#!/bin/sh
# Onboards a rig's fresh phone, as README's Setup does by hand: skip setup, notifications and
# Health allowed, the G7 paired (code 4321), an Omnipod DASH pod paired, Closed Loop on, the watch
# app launched and Read on Apple Watch on. Run after `sim.sh start -fresh`, `sim.sh install` and
# `sim.sh launch phone`, on a phone that has never run Loop (`simctl erase`, or a new pair).
#
#   RIG=<rig> ./tests/onboard.sh [g7|none] [omnipod|dana|tandem|medtrum|none]     the CGM and the pump to add; none leaves it to the
#                                                              caller
#
# Positions are an iPhone of 402 x 874 points (sim.sh sims makes one); labels where the element
# tree reaches. Each step says what it did; a step that fails stops the script.
set -e
cd "$(dirname "$0")/.."
UI=./ui.sh
SIM=./sim.sh
cgm=${1:-g7}
pump=${2:-omnipod}

step() { printf '%s  %s\n' "$(date +%H:%M:%S)" "$*"; }
ui() { "$UI" phone "$@" >/dev/null; }
tree() { "$UI" phone tree >/dev/null; cat "$SPORTMODE_UI/phone.tree"; }
sims_file=.sims${RIG:+-$RIG}
[ -f "$sims_file" ] || { echo "no $sims_file: run sim.sh sims first" >&2; exit 1; }
. ./"$sims_file"
. ./rig.sh
# The first element whose label (or identifier) is the text: the middle of its frame, "x y".
centre() {
	tree | grep -m1 "label: '$1'\|identifier: '$1'" | sed -E 's/.*\{\{([0-9.-]+), ([0-9.-]+)\}, \{([0-9.]+), ([0-9.]+)\}\}.*/\1 \2 \3 \4/' \
		| awk '{printf "%d %d\n", $1 + $3 / 2, $2 + $4 / 2}'
}
shows() { tree | grep -q "label: '$1'"; }
# Waits up to so many seconds for the first of several labels: a screen reads differently from one iOS to the next.
wait_any() { # seconds label...
	local end=$(($(date +%s) + $1)) l; shift
	while [ "$(date +%s)" -lt "$end" ]; do
		for l in "$@"; do "$UI" phone wait 1 "$l" >/dev/null 2>&1 && return 0; done
	done
	echo "none of these came: $*" >&2; return 1
}
# On iOS 26 a pod screen's button takes in the panel around it, and only the part that is drawn answers, near its
# bottom: a tall one is tapped, or slid, there.
tall_button() { # label or identifier: "x y w h" of a button over 100 points tall, else nothing
	tree | grep "Button, [^{]*{{" | grep -m1 "label: '$1'\|identifier: '$1'" \
		| sed -E 's/.*\{\{([0-9.-]+), ([0-9.-]+)\}, \{([0-9.]+), ([0-9.]+)\}\}.*/\1 \2 \3 \4/' | awk '$4 > 100'
}
tap_drawn() {
	set -- "$1" $(tall_button "$1")
	if [ $# -eq 5 ]; then ui tapxy $(awk -v x="$2" -v y="$3" -v w="$4" -v h="$5" 'BEGIN { printf "%d %d", x + w / 2, y + h - 58 }')
	else ui tap "$1"; fi
}
slide_drawn() {
	set -- "$1" $(tall_button "$1")
	if [ $# -eq 5 ]; then ui dragxy $(awk -v x="$2" -v y="$3" -v w="$4" -v h="$5" 'BEGIN { y = y + h - 62; printf "%d %d %d %d", x + 61, y, x + w - 38, y }')
	else ui slide "Slide Button to insert"; fi
}
# Health's sheet: Continue where the element tree has it (its place changes with the sheet's scroll), else at a height.
health_continue() {
	sleep 1
	set -- "$1" $(centre Continue)
	ui tapxy 200 "${3:-$1}"
}
# A second Health sheet can come up at a later tap (12-18: at CGM Status, on fresh pairs): answer it
# as the first, and close the alarms banner it brings back.
health_again() {
	# It can take several seconds to come up (12-18: after the tap's own sheet).
	"$UI" phone wait 8 "Health Access" >/dev/null 2>&1 || return 0
	# On a reinstall Health already holds the answers, and the sheet only says so (12-18).
	if ! shows "Select All 6 Topics" && shows OK; then ui tap OK; sleep 2; shows "Health Access" || ui tap "CGM Status"; return 0; fi
	shows "Select All 6 Topics" && ui tap "Select All 6 Topics"
	ui swipe up; ui swipe up
	sleep 1
	health_continue 819; sleep 2
	ui tap "Past 30 Days and Future Data"; sleep 1
	ui tap Allow; sleep 3
	shows "Alarms are turned OFF" && { ui tapxy 127 565; sleep 2; } || true
	shows "Health Access" || ui tap "CGM Status"
}

# FROM=cgm resumes a run that stopped at the CGM step, past setup, notifications and Health; FROM=pump one past the CGM too; FROM=watch one past Closed Loop.
if [ -z "${FROM:-}" ]; then
step "skip setup (long press on the logo)"
ui wait 20 "Welcome to Loop"
ui pressxy $(centre loopLogo) 3.5
sleep 3
step "notifications allowed; Turn On Alarms closed"
"$UI" phone sys "10 Allow" >/dev/null 2>&1 || true
sleep 1
ui tapxy 127 565     # Turn On Alarms: Close (out of the element tree's reach)
sleep 2
step "Health: all topics, past 30 days, Allow"
if "$UI" phone wait 5 "Turn On All" >/dev/null 2>&1; then
	# iOS 26: one sheet, with no topics and no dates.
	ui tap "Turn On All"
	sleep 1
	ui tap Allow
	sleep 3
else
if ! "$UI" phone wait 10 "Select All 6 Topics" >/dev/null 2>&1; then
	# It comes up at the first tap that needs it.
	ui tap "Pump Status"; ui wait 20 "Select All 6 Topics"
fi
ui tap "Select All 6 Topics"
ui swipe up; ui swipe up
health_continue 826
sleep 2
ui tap "Past 30 Days and Future Data"
sleep 1
ui tap Allow
sleep 3
fi
shows "Alarms are turned OFF" && { ui tapxy 127 565; sleep 2; } || true
# (A pump tap above may have opened Add Pump behind the Health sheet.)
shows Cancel && ui tap Cancel || true
fi

if [ "$cgm" = g7 ] && [ "${FROM:-}" != pump ] && [ "${FROM:-}" != watch ]; then
	step "CGM: Dexcom G7, code 4321, no Share"
	ui tap "CGM Status"
	health_again
	ui tap "Dexcom G7 / ONE+"
	ui tap "Pair Sensor"
	ui "tap~" "Sensor Is On"
	# "Number" since 12-26 in one build, "Code" elsewhere.
	"$UI" phone "tap~" "Enter Number by Hand" >/dev/null 2>&1 || ui "tap~" "Enter Code by Hand"
	ui type 4321
	ui tap Continue
	ui wait 30 "Not Now"
	ui tap "Not Now"
	sleep 2
fi

if [ "$pump" = dana ]; then
step "pump: Dana-i, Novolog, 12 s/U; paired with the rig's Dana"
ui tap "Pump Status"
ui tap "Dana-i/RS"
ui tap Continue          # Dana-i/i2 (selected)
ui tap Continue          # how pairing goes
ui tap Continue          # Novolog (selected)
ui tap Continue          # 12 sec/U (selected)
ui wait 30 VJX00016FI
# A plain button: only its text takes the tap.
set -- $(tree | grep -m1 "StaticText.*label: 'VJX00016FI'" | sed -E 's/.*\{\{([0-9.-]+), ([0-9.-]+)\}, \{([0-9.]+), ([0-9.]+)\}\}.*/\1 \2 \3 \4/')
ui tapxy $(awk -v x="$1" -v w="$3" 'BEGIN{printf "%d", x + w / 2}') $(awk -v y="$2" -v h="$4" 'BEGIN{printf "%d", y + h / 2}')
ui wait 60 "Setup Complete"
ui tap Finish
sleep 3
fi
if [ "$pump" = tandem ]; then
step "pump: Tandem Mobi, Novolog; paired with the rig's faketandem (its default PIN)"
pairing() { curl -s -m 3 -X POST "http://127.0.0.1${POD_API}/api/bluetooth/pairingstate" -d "{\"pairingState\":\"$1\"}" >/dev/null; }
pairing PairStep1
ui tap "Pump Status"
ui tap "Tandem Mobi"
ui tap Continue
ui tap Novolog
ui tap Continue          # insulin type
ui tap Continue          # sound settings
ui wait 30 "Found device Tandem Mobi 123"
pairing PairStep2        # the pump's T button pressed twice
ui wait 30 "Enter device PIN"
ui tap PIN
ui type 123456
ui tap Pair
ui wait 120 "Do Not Load"
ui tap "Do Not Load"
ui wait 10 OK
ui tap OK
ui wait 30 "Setup Complete"
ui tap Finish
sleep 3
fi
if [ "$pump" = medtrum ]; then
step "pump: Medtrum Nano, Novolog; the rig's base 4A12D828, primed and activated"
ui tap "Pump Status"
ui tap "Medtrum Nano"
ui tap Continue
ui wait 10 Novolog
ui tap Novolog
ui tap Continue          # insulin type
ui wait 10 "Patch Settings"
ui tap Continue
ui wait 10 "Serial number"
ui field
ui type 4A12D828
ui tap return            # the keyboard covers the button
ui tap "Save and continue"
ui wait 60 "Start priming"
sleep 5
ui tap "Start priming"
ui wait 180 "Activate Patch"
ui tap "Activate Patch"
sleep 20
ui tap Done
fi
if [ "$pump" = omnipod ]; then
step "pump: Omnipod DASH, Novolog"
ui tap "Pump Status"
ui tap Omnipod
ui tap Continue
ui tap Next
ui tap Next
ui tap Novolog
ui tap Continue
ui tap "Omnipod DASH"
ui tap "Confirm Pod Type"
step "pod: pair, prime, attach"
tap_drawn button_next_action              # Pair Pod
wait_any 120 "Paired" "Pod paired successfully. Continue."     # iOS 27, iOS 26
tap_drawn button_next_action              # Continue
wait_any 20 "Attach Pod" "Continue"
tap_drawn button_next_action              # Continue
ui tap Confirm
step "pod: insert the cannula"
"$UI" phone wait 10 "Slide Button to insert Cannula" >/dev/null 2>&1 || true
slide_drawn "Slide Button to insert Cannula"
ui wait 120 "Cannula inserted successfully. Continue."
tap_drawn "Cannula inserted successfully. Continue."
ui tap Yes
tap_drawn "Finish Setup"
sleep 3
fi

if [ "${FROM:-}" != watch ]; then
step "Closed Loop on"
ui tap Settings
set -- $(tree | grep -m1 "Switch.*identifier: 'settingsViewClosedLoopToggle'" | sed -E 's/.*\{\{([0-9.-]+), ([0-9.-]+)\}, \{([0-9.]+), ([0-9.]+)\}\}.*/\1 \2 \3 \4/')
ui tapxy $(awk -v x="$1" -v w="$3" 'BEGIN{printf "%d", x + w - 40}') $(awk -v y="$2" -v h="$4" 'BEGIN{printf "%d", y + h / 2}')
sleep 1
tree | grep -q "settingsViewClosedLoopToggle', label: '[^']*', value: 1" || { echo "Closed Loop did not turn on" >&2; exit 1; }
ui tap Done

step "watch app launched; the phone relaunched to see it"
"$SIM" launch watch >/dev/null
sleep 10
"$SIM" launch phone >/dev/null
sleep 10
shows "Alarms are turned OFF" && ui tapxy 127 565 || true
fi

if [ "$cgm" = g7 ]; then
	step "G7: Read on Apple Watch on"
	ui tap "CGM Status"
	ui wait 10 "Dexcom G7"
	i=0
	while ! tree | grep -q "Switch, [^,]*, {{[0-9.]*, [1-6][0-9][0-9]\.[0-9]*}.*label: 'Read on Apple Watch'"; do
		i=$((i + 1)); [ $i -le 8 ] || { echo "no Read on Apple Watch switch: is the watch app seen?" >&2; exit 1; }
		ui dragxy 200 600 200 350
	done
	set -- $(tree | grep -m1 "Switch.*label: 'Read on Apple Watch'" | sed -E 's/.*\{\{([0-9.-]+), ([0-9.-]+)\}, \{([0-9.]+), ([0-9.]+)\}\}.*/\1 \2 \3 \4/')
	ui tapxy $(awk -v x="$1" -v w="$3" 'BEGIN{printf "%d", x + w - 40}') $(awk -v y="$2" -v h="$4" 'BEGIN{printf "%d", y + h / 2}')
	sleep 1
	tree | grep -q "Switch.*label: 'Read on Apple Watch', value: 1" || { echo "Read on Apple Watch did not turn on" >&2; exit 1; }
	# Done is out of reach while the sheet is scrolled: back to its top first.
	ui dragxy 200 250 200 800; ui dragxy 200 250 200 800
	ui tap Done
	ui gone 10 "Dexcom G7"
	# The watch's sensor radio can come up before its manager is attached ("Not scanning: no
	# delegate") and then never scans until the next launch: launch it again.
	sleep 5
	"$SIM" launch watch >/dev/null
	step "waiting for the watch to read the sensor itself"
	i=0
	until "$SIM" log g7 200 2>/dev/null | grep -q "authenticated as display type 3"; do
		i=$((i + 1)); [ $i -le 30 ] || { echo "the watch has not read the sensor after 5 minutes" >&2; exit 1; }
		# The relaunch above can lose the same race: once more every 90 s.
		[ $((i % 9)) -ne 0 ] || "$SIM" launch watch >/dev/null
		sleep 10
	done
fi
step "onboarded"

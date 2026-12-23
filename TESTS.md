# The Sport Mode bench tests in the Simulators

Each bench test with its Simulator steps. The rows of the control table they check are in
`Documentation/SportMode/Control.md` in the Loop repository. A tap means the Simulator window;
`sim.sh` is this repository's driver. After a test, `./check.sh T<n> <start time>` prints the lines
that decide it from both apps' logs.

Situations: **phone away** = `sim.sh phone away` (the phone out of reach of the watch, the pod and the
sensor), **watch off** = `sim.sh watch off` (the watch shut down; `watch on` boots it and opens the app),
**pod away** = `sim.sh pod away`. Sensor readings come every 5 minutes; `sim.sh log g7 3` shows the last.

**Other pumps.** A rig names its pump with `PUMP=<name>` in its `.sims-<rig>` file (the Omnipod DASH when
absent). `tests/devices/<name>.sh` then sets what differs for that pump: the tests that cannot apply to it, each
with its reason, which `tests/run.sh` lists in the summary as NOT RUN instead of running (`FORCE=1` runs them);
the words its emulator logs for a dosing command and a stop; and the waits and limits it needs, each with the times
they were measured from. The reasons rest on the table "How each device keeps two controllers apart" in the device
checklist (loop-notes, `reference/SPORT_MODE_DEVICE_CHECKLIST.md`). A limit that is the control document's own
(a take-back reaches the pod in 10 s, else refuses) is checked against the app's own measure, not the time from a tap.

**Medtrum only: `tests/medtrum`** (`TESTS_DIR=$PWD/tests/medtrum SPORTMODE_SIM=$PWD RIG=<rig> ./tests/run.sh H1 H2 H3`).
The patch keeps a record of each dose, and the phone reads the watch's from it when it takes the patch back with the
watch gone. Each compares the phone's dose store with the patch's own records (`doses.py`). H1: a bolus and temp
basals; `GLUCOSE=230 RUNNING=4` with the phone on Temp Basal Only leaves a delivering temp running at the take-back.
H2: the watch goes off in the middle of its bolus. H3: the bolus's record cannot be read (`FAULT=badCrc`, `emptySlot`,
`otherPatchId` or `truncated`). They need medtrum-mac-sim with `/records` (unified-pump-simulator `devport/medtrum-record-faults`).

| Test | What it proves | Tier | Mechanisms | Simulator |
|---|---|---|---|---|
| T1 | Ordinary loan, ended on the watch: takeover, hand-back, insulin check clean, the watch's temp ended | fast | Start (grant), End, records, the watch reading the sensor | Runs |
| T2 | A hand-back that arrives without a pod reading still ends the watch's temp | — | End | No way to cause it; look for it in any run |
| T3 | Phone take-back: the phone takes the pod first, then stops the watch | validation | Take Back | Runs |
| T4 | Take-back with the watch's records missing: the insulin is estimated once, then retired by the records | safety | insulin booking, resume | Runs (the watch app opens at boot, not in the background) |
| T5 | Take-back with the pod out of reach: refused with a message, nothing changes | fast | Take Back | Runs |
| T6 | Offline start, phone back: the phone adopts the loan, check clean | validation | offline Start, the watch reading the sensor with the phone away | Runs |
| T7 | Offline start, watch bolus, phone back first: the phone books the insulin, the watch's records replace it | safety | offline Start, insulin booking | Runs |
| T8 | Watch app restarts during a loan: a resume check before the first cycle | validation | resume | Runs |
| T9 | Watch off longer than 6 hours: no resume, records go home | — | resume | Runs: the 6 hours are simulated by aging the watch's saved last pod reading while it is off |
| T10 | When the offline start is offered (at once, during the wait, after 10 s) | validation | offline Start | Runs |
| T11 | A carb deleted on the watch reaches the phone | validation | records (carbs) | Runs (Loop's own entries; the Simulator has no Health entries to check) |
| T12 | The status screen header survives a rotation around a loan | — | phone screens | Opportunistic |
| T13 | A Start after an offline start that failed at the takeover | fast | offline Start, the take escalating to a search | Runs |
| T14 | A Start within a second of the watch app waking | — | Start | Not run: the first tap after the app comes back is swallowed |
| T15 | Clarifying: emulator or phone at fault | — | — | Not applicable |
| T16 | The phone asks a silent watch, tells the looper once and keeps the loan; a tap takes the pod back | safety, long | Silent watch, Take Back | Runs with the phone app in front: a background app is not woken by simulated Bluetooth |
| T17 | A watch back from off asks before looping; the phone stands it aside | safety | resume, Take Back | Runs |
| T18 | End on the watch with the phone away: refused on screen after 10 s, loan continues | validation | End with the phone away | Runs |
| T19 | The watch back after the phone took the pod back (rows 28, 18, 19): the phone stayed off the pod on silence, the tap took it back, and the revived watch's claim to a loan started before the tap is refused; the watch stands aside before any dose | safety | resume, offline Start | Runs |
| T22 | Start, End and Take Back during a bolus: refused until it ends | safety | Start, End, Take Back (nobody takes the pod mid-bolus) | Runs |
| T23 | A watch bolus that reaches the phone after it handed the pod over: refused and not booked | safety | insulin booking | Runs |
| T24 | A lost answer, then a start without the phone: back, the phone stands aside and reads the pod at once; its pod driver drops the unconfirmed command at the resync and lets go within a minute; the bolus is booked once | safety | insulin booking, standing aside | Runs (the pinned pod simulator resyncs since LoopKit/pod#25); not in a tier yet |
| T25 | A preset started on the watch during a loan, with the phone not told: the watch shows the one its loop doses with, through a relaunch; ended on the watch; the phone has both by the End | validation | presets during a loan, resume | Runs |
| T26 | The watch with no loan, as the stock watch app: the phone's glucose and insulin on board, the phone's carbs in its carb list, a watch bolus and preset through the phone, its own sensor's reading with the phone away. Also for a build without Sport Mode (`SPORT_MODE=off`) | validation | the watch without a loan | Runs |
| T27 | No program crosses a Start: the watch cancels any temp at the takeover and doses nothing until the next sensor reading; after an offline Start the cancel stops the phone's low temp | safety | Start (takeover) | Runs |
| T28 | A Start the watch never confirms: the phone asks nothing and takes the pod back at its first cycle after the grant's 60 s lease; the watch never takes the pod | safety | Start (grant), Take Back | Runs |
| T29 | A sensor connect request the system loses without telling the watch: the watch reads nothing itself (the sensor is the heartbeat, as on the phone); relaunching the watch app repairs it | validation | the watch's own sensor reading | Runs |
| T30 | The phone back within minutes of a watch-only Start, the watch alive: the phone's pod driver finds another controller at its first contact and sends the pod nothing; the phone asks the watch and stands aside (control rows 28, 17) | safety | standing aside, the driver's stop | Runs |
| T31 | The watch's own session count, saved late (the app quit after a cycle, its saved count rolled back): the pod driver takes the resync as the watch's own and the watch keeps looping; read as another controller's, it would stop | safety | the driver's stop, own counter | Runs |
| T32 | The phone back after a watch-only Start, the watch dead (control rows 28, 18): the driver stops, the watch is silent, and the phone stays off the pod, shows the loan as probable and tells at once ("Watch Probably Looping"); the tap on the banner takes the pod back | safety | silence never moves the pod | Runs |
| T33 | The watch finds the phone ran the pod (Take Back with the link down) and the phone is silent (control row 29): the watch stays stopped, tells once, asks again; the stop arrives with the link and the watch stands aside | safety | silence never moves the pod | Runs |
| T34 | A pod fault during a loan, ended from the watch's main screen: the watch raises the pod's alert and shows the pod driver's own Deactivate Pod without a tap (LoopKit's PumpManagerWatchUI); the tap deactivates the pod and the loan ends with no pod | — | a pod fault during a loan, Deactivate Pod on the watch | Runs; uses up the rig's pod |
| T35 | After the watch deactivates a faulted pod, a second Start is refused (no pod on the phone), and the phone holds its pod driver again: not "Pod on Watch", commands not refused | — | a pod fault during a loan, Start (grant) | Runs; uses up the rig's pod, so it needs a new pod after T34 |
| T36 | Two loans in one run of the watch app: the second takeover reaches the pump as the first did, and no central is refused for its restore identifier (the stand-in keeps CoreBluetooth's rule: a second central with an identifier is refused while the first lives) | — | Start (grant), End | Runs; passes on Omnipod and on Medtrum 7e3a1c5. Also passes on the earlier Medtrum drivers (1daeefc, e98e79b): the Simulator frees the old driver within seconds, where the watch kept it 8+ min (12-16). Catches a driver whose old central is still alive at the next loan, not what kept it alive on the watch |
| T37 | A take-back whose missing records arrive after the phone tells the watch to stop and before the phone reads the pod: the insulin check counts them, nothing is booked again as an estimate, and the phone's dose store holds the watch's bolus once. The pod answers `GAP` seconds after the stop (4; on a device 0.2 to 5) | safety | Take Back on the phone, insulin booking | Runs. Fails on the testers' code of 12-17 (Loop f3ac896d8): 0.98 U stored for 0.50 U delivered. Passes with the fix. At `GAP=0` the records come too late to meet the timing, and it says so |

A known limit: the checks compare log times of day without dates, so a test that runs across midnight can count a
line from after midnight as inside an earlier window (seen 10-27 00:00 in T22's "(a) nothing released" check, whose
line was the next loan's grant). Re-run such a failure.

## Tiers, and which tests cover what

A run picks its tests by what a change touches: the fast tier always, plus the tests in the rows of the
mechanisms the change touches (`tests/run.sh fast T6 T8`). The tiers are run sets of `tests/run.sh`.

- **fast** (`run.sh fast`, also `quick`): T1, T5, T13. An ordinary loan, a take-back, an offline start; catches most breakage.
- **safety** (`run.sh safety`): T4, T7, T16, T17, T19, T22, T23, T27, T28, T30, T31, T32, T33, T37. A failure could dose wrongly: insulin not counted or
  counted twice, or two devices dosing.
- **validation** (`run.sh validation`): T3, T6, T8, T10, T11, T18, T25, T26, T29. Everything else that runs.
- **long**: tests that sit through real waits (T16 waits out the watch's overdue report). Timed from a full run.

| Mechanism | Tests |
|---|---|
| Start with the phone near (grant, takeover) | T1, T27, T28, and every test that starts a normal loan |
| End on the watch (hand-back, insulin check) | T1, T18 |
| Take Back on the phone | T3, T5, T16, T17, T28, T37 |
| Nobody takes the pod mid-bolus (or with a command unconfirmed) | T22, T24 |
| Insulin booking (estimates, records replacing them) | T4, T7, T23, T37 |
| Offline Start | T6, T7, T10, T13, T19, T27 |
| The watch off or restarting, resume | T4, T8, T17, T19, T25 |
| Records (carbs) | T11 |
| Presets during a loan (the watch shows the loop's; records to the phone) | T25 |
| The watch without a loan (stock watch behaviour; a build without Sport Mode) | T26 |
| The watch reading the sensor | any test with a loan running; T6 with the phone away; T29 a connect the system loses |
| Silence never moves the pod (the phone or the watch silent) | T16, T32, T33 |
| The pod driver's stop at another controller's session, and its own count | T30, T31 |
| A pod fault during a loan; Deactivate Pod on the watch | T34, T35 |

## Steps

**T1.** Tap Start on the watch. Let two readings pass. Tap End on the watch.
Pass: phone `hand-back check` within ±0.20 U and `temp cancelled`; watch `loan N active`, `insulin check`
within ±0.20 U at each reading, `hand-back`, `phone acknowledged the hand-back`; no watch `booked … U`.

**T2.** In any run, the watch logging `loan closed after N unanswered offers` or `the pod is released and the records keep going to the phone`. Pass: phone `back in control of the pod`, then
`temp cancelled`, with no `reconcile[` between them.

**T3.** During a loan, on the phone tap the pod tile and take the pod back.
Pass within about 5 s: phone `take-back: pod link up`, `telling the watch to stop`, `take-back check`, `temp cancelled`; the
watch closes the loan.

**T4.** Start on the watch, one cycle. `phone away`. Bolus 0.5 U on the watch (confirm with a double tap) and wait for
the pod to accept it. `watch off`. `phone back`. Take the pod back on the phone. Wait one reading. `watch on`.
Pass: phone `take-back check` near the bolus, one `estimate booked`; next reading `insulin check` near
zero and no second booking; watch `resumed loan`, the stop received before any `dosemath`; phone `estimate retired`
when the records arrive.

**T5.** During a loan, `pod away`, take back on the phone. `pod back`, take back again.
Pass: first `take-back refused: no pod link …; the loan is unchanged`, "Couldn't Reach the Pod"; then as T3.

**T6.** `phone away`. Start on the watch, Start Anyway. Two readings. `phone back`. End on the watch.
Pass: watch `offline start confirmed as loan`, `offline loan N active`; phone `adopting the loan the watch started`,
`hand-back check` within ±0.20 U, `temp cancelled`.

**T7.** `phone away`. Offline start on the watch; bolus 0.5 U on the watch. Short: wait 3 minutes, `phone back`,
End on the watch. Full: `watch off` after the bolus, `phone back`, wait one reading, `watch on`, End on
the watch. Pass: phone `estimate booked` at its first reading if it reads the pod before it hears from the watch
(standing aside and booking nothing is also right); next reading near zero; at the hand-back `adopting the loan the watch started`, `estimate
retired`, final check within ±0.20 U.

**T8.** During a loan, `quit watch` then `launch watch` (or `watch off`, `watch on`). Booking case: with the watch
off, take the pod back on the phone and bolus on the phone (passcode 0000), then `watch on`.
Pass: watch `resumed loan`, then at its first pod report `insulin check` within ±0.20 U or `booked … U`, with no
`dosemath` or `enacting` before it.

**T10.** (a) `phone away`, tap Start. (b) Tap Start, `phone away` within 10 s. (c) `quit phone`, tap Start.
Pass: watch (a) `offline start offered now` at the tap; (b) `phone went out of reach during the request`;
(c) `REQUEST TIMED OUT … offering offline start` about 10 s after the tap.

**T11.** Add carbs on the phone. Start a loan. Delete the entry on the watch. End.
Pass: phone `carb DELETE from wrist`, `carb DELETE applied on phone`; the entry gone from the phone's list.

**T13.** `pod away`, `phone away`. Start on the watch, Start Anyway; the takeover fails after about 3 minutes
(`takeover failed`). `pod back`, `phone back`; wait for the phone to read the pod. Normal Start on the watch.
Pass: phone `lending the pod to the watch` numbered above the watch's loan; watch `grant received`, `loan N active`, no `grant rejected`.

**T16.** Start on the watch; bolus 0.5 U on the watch. `watch off`. Keep the phone app in front; touch nothing for
about 12 minutes, then two more sensor readings. Take the pod back on the phone. `watch on`. Pass: phone `asking the
watch whether it holds the pod`, then `telling the looper the watch may not be looping` once only, the notification
"Watch May Not Be Looping", no `taking the pod back: no answer` and no `take-back: pod link up` before the tap; after
the tap `take-back: pod link up`, `take-back check` booking about 0.5 U, `temp cancelled`; the watch back on stands
aside before any dose.

**T17.** Start on the watch, one cycle. `watch off`. Take the pod back on the phone and bolus 0.5 U on the phone
(passcode 0000). `watch on`. Pass: watch `resumed loan`, `told the phone this watch holds the pod`,
`phone took the pod back`, no `dosemath` between `resumed loan` and the take-back.

**T18.** During a loan, `phone away`. Tap End on the watch. Pass: about 10 s later `hand-back not possible`, the
message on screen, the loan continues. `phone back`, End again: a clean hand-back.

**T19.** `phone away`. Offline start on the watch; bolus 0.5 U; `watch off`. `phone back` with the phone app in front:
at its first reading the phone books the insulin and keeps the pod. `watch on`. Pass: phone `no answer from the watch
… keeps the pod`, then `a revived watch's claim to a loan started before this phone took over … revoke`; watch
`resumed loan`, "Checking with your iPhone…", `phone took the pod back`, no `dosemath` between.

**T23.** A watch bolus that reaches the phone after it has handed the pod over. (1) `watch away` (the watch's radio
out of range, its link to the phone up); Start on the watch; after the phone's `lending the pod to the watch`, a 1 U bolus on the watch,
which goes to the phone; `watch back`. (2) `link slow 8 large` (only the grant is slowed: the watch waits 6 s for the request's answer); Start, then at once a 1 U bolus on the watch, which arrives
after the grant. Pass, for each: the phone's system log `Refusing watch bolus while the pod is on loan`, a phone
notification "Bolus Not Delivered", the pod's total not moved by it, no `MANUAL BOLUS` on the phone, the loan
`loan N active` and its End's check clean. The watch's bolus is a live message, and the phone drops one over 30 s old, so a
bolus queued while the phone was away cannot reach it later.

**T25.** Start on the watch. `link down`. On the watch's actions page tap Presets, the Jogging card, and turn the
crown to start it. `link up`; `quit watch` and launch it again (the loan resumes; the watch fetches the phone's
settings, which may not have the preset yet). Tap Presets. Pass: watch `override Jogging in effect`, `phone not told`,
`resumed loan`; the Presets sheet shows the active preset ("Turn Digital Crown to End"), not the list.
Turn the crown to end it: watch `override ended; schedules apply unscaled`, and the sheet no
longer shows it active. End on the watch: the phone's system log `[override] from watch: APPLIED` and `CLEARED`, and
the End's check clean.

**T26.** No loan. On the watch's chart page: the glucose (within 30 of the sensor's) and the phone's active insulin.
Add 12 g on the phone: the watch's carb list total goes up 12 g within a minute. A 0.5 U bolus on the watch: the
chart page's last bolus reads 0.5 U. Start Walking from the watch's Presets: the phone's system log `Set Preset from
watch`, the Presets sheet shows it active; end it with the crown. `phone away`, `glucose 190`: within 7 minutes the
chart page shows 19x from the watch's own reading. For a build without Sport Mode: remove `SPORT_MODE_ENABLED` from the
workspace's `LoopConfigOverride.xcconfig`, build into a rig of its own (`APPS=…/build/dd-off/Build/Products` in its
`.sims-<rig>`; `sim.sh apps`, then put the file back), install, and run `RIG=<rig> SPORT_MODE=off tests/run.sh T26`.
Passed 10-26 on rig B (no Sport Mode pages on the watch; every check ok).

**T27.** (a) Start on the watch with the phone running a temp: the watch's takeover sends the pod a cancel and nothing
else; its first dose comes at the next sensor reading. (b) `phone away`, sensor held low so the phone sets a low
temp, Start without the phone: the cancel stops that temp on the pod; the watch's first cycle, at the next reading,
sets its own.

**T28.** `watch away` (pod and sensor out of the watch's reach). Start; once the watch has the grant, `link down`.
The phone asks the watch nothing and takes the pod back at its first cycle after the 60 s lease, with its notice;
`link up`, `watch back`: the watch never takes the pod.

**T29.** No loan. Once the watch has read the sensor and placed its next request, `watch lose-connect` (the
Bluetooth stand-in drops that request and tells the watch nothing, as the system did once on 2026-10-05 after an
install). For the next two sensor readings the watch reads nothing itself. `launch watch`: it reads again at the next
reading.

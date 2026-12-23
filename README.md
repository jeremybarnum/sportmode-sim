# Sport Mode in the Simulators

Runs Loop's Sport Mode with no devices: the phone app and the watch app in a paired pair of
Simulators, a simulated pod and a simulated sensor on the Mac. The Sport Mode bench tests run here,
with the phone and the watch going out of reach, the watch shutting down and the pod going out of
reach all done by commands. [TESTS.md](TESTS.md) has each test's steps.

**What to test:** the branch `next-dev-SportMode-PRs` of
[jeremybarnum/LoopWorkspace](https://github.com/jeremybarnum/LoopWorkspace/tree/next-dev-SportMode-PRs).
It holds every open Sport Mode pull request together (the Loop pull request and the ones stacked on it,
with their LoopKit, OmnipodKit, G7SensorKit and service changes), so a run here tests what is under
review. `SportMode-bench` is the developer's day-to-day build, ahead of the pull requests at times.

It is built on LoopKit's pod simulator and G7 simulator and the ImpossiBLE Bluetooth shim, with
changes to each, on these forks:

| Piece | What it adds | Where |
|---|---|---|
| ImpossiBLE | The shim built for the watchOS Simulator too; a reconnect made inside didDisconnect keeps its app | `jeremybarnum/ImpossiBLE` `keep-owner-on-reconnect`; g7sim carries it as patch 0007 |
| impossible-mux (in g7sim) | Several apps at once: one holds a peripheral, the others' connects wait for it, as over the air; an out-of-range switch per app and per simulator | `jeremybarnum/g7sim` `main` |
| G7 simulator | The phone and the watch are each a display of their own behind the mux | same branch |
| Pod simulator | Insulin delivered over time, as a pod does: basal by the schedule, temps, a bolus pulse by pulse | `jeremybarnum/pod` `delivery-over-time` |
| SimLink (here) | Parts the phone and the watch on command, and carries WatchConnectivity's queued transfers, which the paired Simulators deliver only when an app launches | `SimLink.m` |

## Setup

Needs a Mac with Xcode and its iOS and watchOS Simulator runtimes, Go (to build the simulators and
the mux), xcodegen (`brew install xcodegen`, for the tap drivers), and a LoopWorkspace checkout:

```sh
git clone https://github.com/jeremybarnum/LoopWorkspace ~/src/LoopWorkspace   # tree.sh fetches the submodules
```

Then, from this repository:

```sh
./tree.sh ~/src/LoopWorkspace next-dev-SportMode-PRs   # the branch to test, plus the Simulator aids (below)
./sim.sh build        # clones and builds the simulators, the mux and the libraries into build/
./sim.sh sims         # creates and pairs "Sport Mode Phone" and "Sport Mode Watch" (ids in .sims)
WORKSPACE=~/src/LoopWorkspace ./sim.sh apps   # builds Loop's phone and watch apps for them
./sim.sh install
TIME_SCALE=5 ./sim.sh start -fresh   # a new pod and sensor; the time scale is optional (Faster runs)
./sim.sh launch phone
```

`tree.sh` checks out the superproject branch from the checkout's origin (or keeps the current one when
none is named) on a local branch `sim-testing`, and applies the Simulator-only aids as local commits;
nothing is pushed, and nothing of the aids reaches a device build. The aids for the next-dev line
(`aids/next-dev`) are four:
- **The watch bolus by double tap.** A watch bolus is confirmed by turning the crown, which a test cannot
  do on that screen in the Simulator; a double tap confirms it in Simulator builds.
- **The time scale**, behind the `SIMULATED_TIME_SCALE_ENABLED` flag (see Faster runs).
- **The harness's logging**: log files the checks read, the watch's log sent to the phone, and a debug
  page on the watch.
- **Sport Mode on**: `SPORT_MODE_ENABLED` and the watch's entitlements (its workout session and
  time-sensitive notifications) in `LoopConfigOverride.xcconfig`. `next-dev-SportMode-PRs` already has
  them; the aid adds only what is missing.

An aid that no longer applies to the branch stops `tree.sh` with "the aid needs a version for it".

**Onboard the phone once** (the Simulators keep it): `RIG=<rig> ./tests/onboard.sh` does every step below on a
phone that has never run Loop (after `sim.sh start -fresh`, `sim.sh install`, `sim.sh launch phone`), about 5
minutes; or by hand in the Simulator window or with `ui.sh`:
- On Welcome, hold the Loop logo for 3 s (2 s is not enough; `ui.sh phone pressxy 201 337 3.5`):
  setup is skipped with example settings. At the first tap after that, allow Health access ("Turn On
  All", Allow), and close "Turn On Alarms": a Simulator app cannot have critical alerts, so it comes up
  at each launch.
- CGM: tap the CGM status at the top left, "Dexcom G7 / ONE+", Pair Sensor, "Sensor Is On, Continue",
  "Enter Code by Hand": 4321, Continue; then Not Now for Dexcom Share.
- Pump: tap the pump status at the top right, Omnipod, Continue, Next, Next, an insulin, Continue,
  Omnipod DASH, Confirm Pod Type, then the "Pair pod." button at the bottom; after priming Continue,
  Continue, Confirm; slide to insert the cannula, Continue, **Yes** when asked about the cannula site
  (No leads to deactivating the pod), Finish Setup. The buttons at the bottom of the pod screens carry
  sentence labels ("Pod paired successfully. Continue."), so with `ui.sh` tap them by those.
- Settings: switch Closed Loop on (the switch at the right of its row; a tap on the label does not
  toggle it), then Done. The skipped setup leaves it off, and the tests expect the loop closed.

Then `./sim.sh launch watch`, and `./sim.sh launch phone` again: the phone sees a watch app installed
after it only at its next launch. The link is up when the watch's log shows the phone's data arriving
(`./sim.sh log watch` has lines with `src=phone`). If it does not, install the apps again with the pair
booted (`sim.sh install` keeps their data) and relaunch both. Then, in the G7's settings on the phone
(tap the CGM status), switch **Read on Apple Watch** on, under Apple Watch: the watch reads the
sensor itself only with it, and Sport Mode refuses to start without it. Before the first Start wait
for the watch to read the sensor. A bolus on the phone asks the Simulator's passcode: 0000.

Then `./tests/run.sh quick` (about 5 minutes at scale 5) shows the rig works.

## Commands

`./sim.sh` with no argument prints them all.

| Situation | Command |
|---|---|
| Phone out of reach of everything (Bluetooth and Wi-Fi off) | `phone away`, `phone back` |
| Pod out of reach of both | `pod away`, `pod back` |
| Pod and sensor out of the watch's reach, the phone still linked | `watch away`, `watch back` |
| Watch shut down | `watch off`, `watch on` (boots, opens the app, then the link comes up) |
| An app force-quit | `quit phone`, `quit watch`; `launch` to reopen |
| What is out of range | `range` |

Logs: `log phone|watch|pod|g7|mux [lines]`, `since phone|watch HH:MM:SS [regex]`, and
`./check.sh T<n> HH:MM:SS` for a test's lines. `MUX_TRACE=1 ./sim.sh start` logs every request.
They read a shut-down Simulator's app logs too. `start` keeps each simulator's earlier log beside the
new one (`pod-<time>.log`, the five newest), and `tests/run.sh` keeps each test's stretch of all five
logs in `build/results/<run>/<test>/`, since the apps' own logs roll over.

## Taps without a person (trial)

`ui.sh` presses buttons in the apps by the labels on screen, through a UI test that attaches to the
running app (`ui/Driver.swift`; needs `xcodegen`). `./ui.sh build` once, then for example:

```sh
./ui.sh watch tap "Start Sport Mode"
./ui.sh watch wait 60 End
./ui.sh phone tap "Sport Mode Active" && ./ui.sh phone tap "Reclaim Now"
./ui.sh watch double "Turn Digital"     # confirms a watch bolus (the Simulator's double tap)
./ui.sh phone systype '0000\n'          # the passcode a phone bolus asks for
```

A driver attaches in 10–17 s and restarts by itself after `watch off`; a tap takes under a second.
The crown cannot be turned from a test in the Simulator for Loop's bolus confirmation, so the
double tap stays. A step whose screen changes under it (a sheet closing) can end the driver; the next
command attaches a new one.

## Tests without a person

`tests/T<n>.sh` runs a bench test start to finish: it resets to a known state (everything in range,
both apps up, no loan), does the taps and the situations, waits on the apps' logs, checks the
test's pass lines, and ends in PASS or FAIL. `tests/run.sh` runs all of them in a row (or the ones
named) and keeps each one's output under `build/results/`.

Scripted: T1, T3–T11, T13, T16–T19, T22–T37. T9's six hours are simulated by aging the watch's saved
last pod reading while it is off. T34 and T35 each end with the pod deactivated, and the pod simulator
then exits: before the next test that needs a pod, `./sim.sh stop`, `TIME_SCALE=5 ./sim.sh start
-fresh-pod`, launch both apps and pair a new pod on the phone. In a full run T35 follows T34 without a
pod and fails at its Start; run it again on its own after a new pod. Not scripted: T2 (no way to cause it), T12 (opportunistic), T14 (a tap
within a second of the watch waking), T15 (a clarifying test for the hardware emulator).

`tests/run.sh quick` runs T1, T5 and T13, a check between review rounds that catches most breakage:
an ordinary loan (takeover, records, hand-back, audit), a take-back with the pod out of reach (settle,
verification, stop), and an offline start whose take stalls (the escalation to a scan). It took 4 min
14 s at scale 5 (T1 1:13, T5 0:35, T13 2:26). Tests named after it run too: `quick T22`. The full run
stays the gate before a pull request. `tests/run.sh safety` and `tests/run.sh validation` run the other
tiers in TESTS.md.

A fresh watch app gets the phone's standing copy (for an offline start) only after its first
normal Start, so run a test with a normal Start (T1 or T3) before T6, T7, T10, T13 and T19;
`run.sh` with no argument runs them in number order, which does that.

## Faster runs

`TIME_SCALE=5 ./sim.sh start`, then `./sim.sh launch phone` and `launch watch`: the sensor reads every
60 s instead of 300, and the apps, launched with `SPORTMODE_TIME_SCALE=5`, divide their own waits by
5: Loop's 4.2-minute loop rate limit on both phone and watch, the take-back's settle, the standing
copy's refresh, and the cycle part of the watch's report overdue (one cycle plus a minute's margin:
6 min at scale 1, 2 min at scale 5). Timestamps are real; only waits shrink. Not scaled, because
they are real latencies: the 10 s and 30 s answer waits, the 60 s takeover lease, resend throttles,
and the margin. An earlier, shorter set took 30 min at scale 5 against 49 at real time; the rest is taps,
answer waits and bolus delivery, which are real. The scale needs a Loop built from a branch that has it
(`tree.sh` adds it); without it the apps run at real time and only the sensor is faster. Use one
scale for a sensor's whole life: restarting the sensor simulator at another interval re-indexes
its readings.

## After a new sensor

`start -fresh` makes a new sensor with the same serial, so the same name (DXCMzi) and a new activation
date. The apps do not notice by themselves. The phone keeps the old session's activation date: it shows
"Pair New Sensor" once that date makes the sensor expired, and its glucose store drops every new reading
whose identifier (activation date, name, sensor time) an old-session reading already has. Seen
2026-11-27: the sensor was renewed on 11-26, the phone stored no glucose from 11-26 15:46, and T16 failed
because a phone that does not see the sensor never asks a silent watch. The log line is
"Skipping adding glucose sample due to existing cached sync identifier" at a reading's first delivery.

After `-fresh`, delete the CGM on the phone and add it again (the CGM status, Delete CGM, then Dexcom
G7 / ONE+, Pair Sensor, code 4321, as in Setup), and switch Read on Apple Watch on again. Pair New
Sensor is not enough: the G7 kit sees the same name, logs "the sensor already being followed … keeping
its session", and keeps the old date. A fresh CGM logs "New sensor DXCMzi discovered, activated at" with
the simulator's date. Since build 1365 (production, 2026-12-03) the watch also withholds Start while
its sensor session has ended, showing "Sensor expired" where Start should be, so every test stops at
the reset with "could not get the watch back to Start". A real new G7 has a new name, so this is the
rig's problem only.

## A Medtrum rig

The pod's place can be taken by a simulated Medtrum patch, for a Loop build with the Medtrum Sport Mode
prototype (MedtrumKit's `medtrum-sim/watch` work; the apps' Simulator shortcuts off). Two simulators of the
patch, both built by `./sim.sh build` (or `./sim.sh build-medtrum` alone) at the commits pinned at the top
of `sim.sh`:
- `build/medtrum-sim`: `jeremybarnum/medtrum-sim`, Go around ESP-Sim's C patch core.
- `build/medtrum-mac-sim`: the Medtrum patch of `jeremybarnum/unified-pump-simulator` (branch
  `sportmode/rig`; a fork of `bastiaanv/unified-pump-simulator` by way of `yurique`'s patch-records work),
  Swift, written from the driver's side. The same patch, as a Mac app, serves a real phone or watch over the
  Mac's own Bluetooth.

Both take the pod simulator's command line and answer `GET /status` with `delivered`, so the rig runs
either: in the rig's `.sims-<rig>`, `POD_SIM=$out/medtrum-sim` or `POD_SIM=$out/medtrum-mac-sim`, with its
own `SLOT`. On the phone, the pump is set up as a Medtrum Nano 200U with base serial `4A12D828`, primed and
activated through the Medtrum screens; the passcode prompt at Deactivate Patch takes
`./ui.sh phone systype '0000\n'`, as for a phone bolus. Switching a rig from one simulator to the other: deactivate the
patch on the phone first, then give the new simulator the old one's Bluetooth identity (the watch keeps
its own handle on the base between loans): the Go simulator keeps it as `peripheral` in
`build/run-<rig>/pod-state.toml`, the Swift one as `medtrumMacSim.peripheralID` in its state file
(PlistBuddy). Start with `-fresh-pod` and set up the new patch. Pod-only tests (T24, T27, T31, T34, T35)
fail on a Medtrum rig.

## A Dexcom G6 rig

A rig whose `.sims-<rig>` sets `G6_SIM=<path>/g6-sim` (built from `jeremybarnum/g6-sim`: `go build -o g6-sim .`)
runs a simulated G6 transmitter beside the G7, on `impossible-g6.sock` with its API on port 8086+10n. A fresh
start makes transmitter `8G1234` (`G6_ID` for another); readings come as often as the G7's. In the phone's CGM setup:
Dexcom G6 / ONE, that id. `sim.sh glucose <mg/dL>` sets both sensors; `sim.sh log g6` shows its log. The apps
need a build where CGMBLEKit's made-up Simulator readings are off (CGMBLEKit `devport/g6`).

## Two rigs at once

Rigs run side by side when they are in different slots: `SLOT=1` in a second rig's `.sims-<rig>`
gives it its own sockets, SimLink files and tap-driver folder under `/tmp/sportmode-1`, and ports
8097–8099 (`rig.sh`). Slot 0, the default, keeps a single rig's `/tmp` paths and ports 8087–8089. The
apps' Bluetooth stand-in finds its rig's mux through `IMPOSSIBLE_SOCKET`, which `sim.sh launch` sets
(the library reads it with this repository's patch in `impossible-patches`; `./sim.sh build` applies
it). A second rig needs its own Simulator pair and onboarding (`RIG=<it> ./sim.sh sims`, `install`,
`start`, `launch`), and the tap drivers rebuilt once (`./ui.sh build`) to read their folder from
`ui.sh`. A rig can use another's app build instead of its own: `APPS=<this folder>/build/dd/Build/Products`
in its `.sims-<rig>`. Long tests suit it best, since they mostly wait: run them there while the other rig runs the
rest. Both rigs load the Mac; WatchConnectivity in the Simulators slows under heavy load, so check
`uptime` and rerun a timing failure once. Rigs of different checkouts share the slots too: `start`
refuses a slot whose ports another checkout's rig already holds, and names it.

## Bluetooth timing

Each Bluetooth connect takes 1.5 s, as over a radio (`CONNECT_DELAY` at `start`, `0` for at once): at once,
an app launching beside its pod connects before it has finished starting, and stock Loop then stops on a
launch-order bug that a device rarely meets.

## What it does not cover

- Without `ui.sh`, taps go through the Simulator window; the first tap after a page change or after the
  watch wakes is often swallowed: check the log and tap again.
- A backgrounded app is not woken by simulated Bluetooth, so a locked phone (T16) and the watch app's
  background life are not reproduced. The G7 simulator's suspender would do it, one per app.
- The paired Simulators' reachability is not a device's; `sim.sh` and SimLink correct the known
  differences (a shut-down watch reads reachable; a live message to a watch app not yet running is lost).
- The pod simulator does not filter scans by service.

A full pass of the 29 scripted tests took 83 minutes at scale 5 (2026-12-14).

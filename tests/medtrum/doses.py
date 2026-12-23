#!/usr/bin/env python3
"""The patch's own records against the phone's dose store: each dose there once, with its time and amount.

  doses.py <phone Simulator> <app group's bundle> <patch API port> <since, epoch seconds> [missing record numbers]

Prints both lists, each difference, and exits 1 when there is one. A record number given as missing (made
unreadable in the test) must not be in the store. The store is the one insulin on board is computed from."""
import calendar, json, os, sqlite3, subprocess, sys, time, urllib.request

sim, bundle, port, since = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
missing = {int(n) for n in sys.argv[5:]}
APPLE = 978307200
clock = lambda t: time.strftime("%H:%M:%S", time.localtime(t))
epoch = lambda s: calendar.timegm(time.strptime(s, "%Y-%m-%dT%H:%M:%SZ"))

groups = subprocess.run(["xcrun", "simctl", "get_app_container", sim, bundle, "groups"], capture_output=True, text=True).stdout
db = next(p for line in groups.splitlines() if (p := line.split("\t")[-1].split(" ")[-1] + "/com.loopkit.LoopKit/Model.sqlite") and os.path.exists(p))
rows = sqlite3.connect(f"file:{db}?mode=ro", uri=True).execute(
    "select ZSTARTDATE, ZENDDATE, ZPROGRAMMEDUNITS, ZPROGRAMMEDTEMPBASALRATE, ZDELIVEREDUNITS, ZISMUTABLE, ZREASON, ZSYNCIDENTIFIER"
    " from ZCACHEDINSULINDELIVERYOBJECT where ZDELETEDAT is null and ZENDDATE >= ? order by ZSTARTDATE", (since - APPLE,)).fetchall()
boluses, temps = [], {}
for start, end, programmed, rate, delivered, mutable, reason, sync in rows:
    dose = {"start": start + APPLE, "end": end + APPLE, "units": delivered if delivered is not None else programmed, "mutable": mutable, "sync": sync or ""}
    if rate is not None:
        # A temp basal can be stored in pieces, cut at the schedule: one dose, its identifier starting each piece's.
        key = next((k for k in temps if dose["sync"].startswith(k)), None)
        if key is None: temps[dose["sync"]] = dict(dose, rate=rate)
        else:
            temps[key]["end"] = max(temps[key]["end"], dose["end"]); temps[key]["units"] = (temps[key]["units"] or 0) + (dose["units"] or 0)
    elif reason == 2: boluses.append(dose)
temps = [t for t in temps.values() if t["end"] > t["start"]]

records = [r for r in json.load(urllib.request.urlopen(f"http://127.0.0.1:{port}/records", timeout=5))
           if (r["type"] == "BOLUS" and r["requested"] > 0) or (r["type"] == "BASAL" and r["basalType"] in (6, 7) and r["end"] != r["start"])]
for r in records:
    r["at"] = epoch(r["start"]); r["until"] = epoch(r["end"]) if "end" in r else r["at"]
records = [r for r in records if r["at"] >= since]

bad = []
def match(kind, stored, name):
    used = []
    for r in [r for r in records if r["type"] == kind]:
        found = [d for d in stored if abs(d["start"] - r["at"]) <= 3]
        used += [id(d) for d in found]
        what = f"record {r['number']} {name} {clock(r['at'])} {r['delivered']:.2f} U"
        if kind == "BASAL": what += f" until {clock(r['until'])} at {r['rate']:.2f} U/h"
        if r["number"] in missing:
            print(f"  {what}: made unreadable; stored {len(found)} times")
            if found: bad.append(what + ": stored though unreadable")
            continue
        if len(found) != 1:
            print(f"  {what}: stored {len(found)} times"); bad.append(what + f": stored {len(found)} times"); continue
        d = found[0]
        wrong = []
        if abs((d["units"] or 0) - r["delivered"]) > 0.026: wrong.append(f"stored as {d['units']:.2f} U")
        if kind == "BASAL" and abs(d["end"] - r["until"]) > 5: wrong.append(f"stored until {clock(d['end'])}")
        if d["mutable"]: wrong.append("stored as still running")
        print(f"  {what}: once{', ' + '; '.join(wrong) if wrong else ''}")
        if wrong: bad.append(what + ": " + "; ".join(wrong))
    for d in stored:
        if id(d) in used or d["start"] < since: continue
        what = f"{name} {clock(d['start'])} to {clock(d['end'])} {d['units'] or 0:.2f} U"
        if d["mutable"] and kind == "BASAL": print(f"  running: {what}"); continue
        estimate = "estimate " if d["sync"].startswith("LOAN-AUDIT-GAP") else ""
        print(f"  not a record of the patch's: {estimate}{what} ({d['sync'][:24]})"); bad.append(f"{estimate}{what} is not in the patch's history")
match("BOLUS", boluses, "bolus")
match("BASAL", temps, "temp basal")
if sum(bool(t["mutable"]) for t in temps) > 1: bad.append("more than one temp basal stored as running")
print("SAME" if not bad else "DIFFERENT: " + "; ".join(bad))
sys.exit(bool(bad))

#!/usr/bin/env python3
"""At the phone's "telling the watch to stop": the pod goes out of the phone's reach for some seconds, and
the link between the phone and the watch comes up. Started before the tap; the reaction takes milliseconds,
which a shell loop's does not.

after-the-stop.py <phone log> <mux API port> <phone app id> <sim.sh> <pod gap, seconds; 0: none>
"""
import http.client
import subprocess
import sys
import time

log, port, app, sim, gap = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4], float(sys.argv[5])


def pod_in_reach(mux, yes):
    mux.request("POST", "/range?app=%s&in=%d" % (app, yes))
    mux.getresponse().read()


mux = http.client.HTTPConnection("localhost", port, timeout=3)
mux.connect()
end = time.time() + 60
with open(log, errors="replace") as f:
    f.seek(0, 2)
    while time.time() < end:
        line = f.readline()
        if not line:
            time.sleep(0.002)
            continue
        if "telling the watch to stop" in line:
            if gap:
                pod_in_reach(mux, 0)
            cut = time.time()
            subprocess.run([sim, "link", "up"], stdout=subprocess.DEVNULL)
            if gap:
                time.sleep(gap)
                pod_in_reach(http.client.HTTPConnection("localhost", port, timeout=3), 1)
            print("stop told at %s; pod out of reach from %s for %.1f s" % (
                line[11:23], time.strftime("%H:%M:%S", time.localtime(cut)) + ("%.3f" % (cut % 1))[1:], gap))
            sys.exit(0)
print("the phone never told the watch to stop")
sys.exit(1)

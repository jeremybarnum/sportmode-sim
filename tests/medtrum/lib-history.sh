# For the tests of the patch's history (sourced after lib.sh).
trap '"$SIM" glucose sine 120 50 >/dev/null 2>&1; "$SIM" phone back >/dev/null 2>&1; record_fault 0 normal; [ -e "$RUN/watch-off" ] && "$SIM" watch on >/dev/null 2>&1' EXIT
PORT=${POD_API#:}
here=$(cd "$(dirname "$0")" && pwd)

record_fault() { curl -s -m 3 -X POST "127.0.0.1:$PORT/records?number=$1&fault=$2" >/dev/null 2>&1; }
newest_record() { curl -s -m 3 "127.0.0.1:$PORT/status" | sed -n 's/.*"newestRecord" *: *\([0-9]*\).*/\1/p'; }
# The number of the last bolus record.
bolus_record() { curl -s -m 3 "127.0.0.1:$PORT/records" | python3 -c 'import json,sys; print([r["number"] for r in json.load(sys.stdin) if r["type"] == "BOLUS"][-1])'; }

# The phone's store holds each dose of the patch's history since an epoch second once.
expect_same_doses() { # since what [record numbers made unreadable]
	local s=$1 what=$2 out; shift 2
	if out=$(python3 "$here/doses.py" "$PHONE_SIM_ID" "$("$SIM" bundle phone)" "$PORT" "$s" "$@"); then pass "$what" "$(echo "$out" | tail -1)"
	else fail "$what" "$(echo "$out" | tail -1)"; fi
	echo "$out" | sed 's/^/      /'
}
# The driver's own lines go to the system log.
expect_oslog() { # since text what
	local l; l=$(oslog_wait "$1" "$2" 20)
	if [ -n "$l" ]; then pass "$3" "$(echo "$l" | sed 's/.*\] //')"; else fail "$3" "no system log line with $2"; fi
}

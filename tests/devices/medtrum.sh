# Medtrum Nano (MedtrumKit, medtrum-mac-sim). How the patch keeps two controllers apart, and so why each
# line here: the device checklist's table "How each device keeps two controllers apart" (loop-notes,
# reference/SPORT_MODE_DEVICE_CHECKLIST.md). Tests of its own: tests/medtrum (its README line in TESTS.md).

not_run T24 "the Omnipod holding a command and answering a stale session count; the Medtrum patch has neither"
not_run T27 "the Omnipod's own commands; fails on a Medtrum rig (sim-harness README)"
not_run T31 "the Omnipod's session count, saved late; the Medtrum patch has none"
not_run T34 "a pod fault ended by Deactivate Pod on the watch; not built for the Medtrum patch"
not_run T35 "follows T34's deactivated pod"
not_run T4 "the watch's insulin missing from the books at a take-back: this driver reads it from the patch; tests/medtrum H1 (and H3, a record it cannot read) stand for it"

# The phone reads the other device's doses from the pump, so a take-back with the watch gone books no estimate.
PUMP_READS_OTHERS_DOSES=1
# What reached the patch, in the emulator's log.
PUMP_PROGRAM_WORDS=${PUMP_PROGRAM_WORDS:-'SET_TEMP_BASAL|SET_BOLUS'}
PUMP_STOP_WORDS=${PUMP_STOP_WORDS:-'CANCEL_TEMP_BASAL'}
